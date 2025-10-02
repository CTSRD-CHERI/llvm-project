//===- Compartments.cpp ---------------------------------------------------===//
//
// Part of the LLVM Project, under the Apache License v2.0 with LLVM Exceptions.
// See https://llvm.org/LICENSE.txt for license information.
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
//
//===----------------------------------------------------------------------===//
//
// This file contains support for sub-object compartments.
//
//===----------------------------------------------------------------------===//

#include "Compartments.h"
#include "Arch/Cheri.h"
#include "Config.h"
#include "InputFiles.h"
#include "SyntheticSections.h"
#include "llvm/Support/Errc.h"
#include "llvm/Support/GlobPattern.h"
#include "llvm/Support/JSON.h"
#include "llvm/Support/Path.h"

#include <list>
#include <set>

using namespace llvm;
using namespace llvm::object;
using namespace lld;
using namespace lld::elf;

// ELF relocations describe inter-section dependencies where the input
// section S1 containing the relocation address depends on the input
// section S2 that defines the target symbol.
//
// SectionDepends is a map of each S2 section that holds a logical
// list of unique <S1, RelExpr> tuples that target S2.  This
// list is actually stored as a map where each tuple is mapped to the
// first Symbol targeted by such a tuple.  This permits using the
// Symbol's name in diagnostic messages.
typedef std::pair<InputSectionBase *, RelExpr> SectionKey;
typedef std::unordered_map<SectionKey, Symbol &> SectionDeps;
typedef std::map<InputSectionBase *, SectionDeps> SectionDepends;

// CompartmentDeps is constructed by walking a single SectionDeps
// collapsing entries from multiple <section, relocation, symbol>
// tuples down to a single representative <section, symbol> pair from
// each Compartment.
typedef std::pair<const InputSectionBase *, const Symbol *> CompartmentValue;
typedef std::map<Compartment *, CompartmentValue> CompartmentDeps;

namespace std {
template <> struct less<Compartment *> {
  bool operator()(const Compartment *lhs, const Compartment *rhs) const {
    if (lhs->isDefault() || rhs->isDefault())
      return !rhs->isDefault();

    return lhs->name.compare(rhs->name) < 0;
  }
};

template <> struct less<InputSectionBase *> {
  bool operator()(const InputSectionBase *lhs,
                  const InputSectionBase *rhs) const {
    if (lhs->file != nullptr || rhs->file != nullptr) {
      if (lhs->file == nullptr)
        return true;
      if (rhs->file == nullptr)
        return false;

      int rval = lhs->file->getName().compare(rhs->file->getName());
      if (rval < 0)
        return true;
      if (rval > 0)
        return false;
    }

    return lhs->name.compare(rhs->name) < 0;
  }
};

template <> struct hash<SectionKey> {
  size_t operator()(SectionKey A) const {
    size_t h1 = std::hash<InputSectionBase *>{}(A.first);
    size_t h2 = std::hash<RelExpr>{}(A.second);
    return h1 ^ (h2 << 1);
  }
};
} // namespace std

namespace lld {
namespace elf {

class CompartmentAcls {
  struct ParsedAcl {
    GlobPattern subject;
    CompartmentPermissions permissions;
    std::vector<GlobPattern> symbols;
    std::vector<GlobPattern> compartments;
  };

public:
  bool addRule(const CompartmentAcl &acl) {
    ParsedAcl p;

    Expected<GlobPattern> subject = GlobPattern::create(acl.subject);
    if (!subject) {
      error(toString(subject.takeError()));
      return false;
    }
    p.subject = std::move(*subject);
    p.permissions = acl.permissions;
    for (const auto &sym : acl.symbols) {
      Expected<GlobPattern> glob = GlobPattern::create(sym);
      if (!glob) {
        error(toString(glob.takeError()));
        return false;
      }
      p.symbols.emplace_back(std::move(*glob));
    }
    for (const auto &compart : acl.compartments) {
      Expected<GlobPattern> glob = GlobPattern::create(compart);
      if (!glob) {
        error(toString(glob.takeError()));
        return false;
      }
      p.compartments.emplace_back(std::move(*glob));
    }
    rules.emplace_back(p);
    return true;
  }

  bool empty() const { return rules.empty(); }

  template <class Pred>
  bool hasMatch(const Compartment &c, const Symbol &sym, Pred p) const {
    const Compartment *symCompart = sym.containingCompartment();

    // Access within the compartment is always permitted
    if (symCompart == &c)
      return true;

    bool matchedAnySubject = false;

    // The default compartment matches the empty string.  Unnamed symbols only
    // match the glob pattern "*".
    for (const auto &rule : rules) {
      // Check the subject.
      if (!rule.subject.isTrivialMatchAll()) {
        if (!rule.subject.match(c.isDefault() ? "" : c.name))
          continue;
      }
      matchedAnySubject = true;

      // Check the objects.
      StringRef symName = sym.getName();
      bool matches = false;
      for (const auto &glob : rule.symbols) {
        if (glob.isTrivialMatchAll()) {
          matches = true;
          break;
        }
        if (!symName.empty() && glob.match(symName)) {
          matches = true;
          break;
        }
      }
      if (!matches) {
        for (const auto &glob : rule.compartments) {
          if (glob.isTrivialMatchAll()) {
            matches = true;
            break;
          }
          if (symCompart &&
              glob.match(symCompart->isDefault() ? "" : symCompart->name)) {
            matches = true;
            break;
          }
        }
      }
      if (!matches)
        continue;

      if (p(rule.permissions))
        return true;
    }
    if (matchedAnySubject)
      return false;
    else
      return true;
  }

  template <class Pred>
  bool hasMatch(const Compartment &c, const Compartment &target, Pred p) const {
    // Access within the compartment is always permitted
    if (&target == &c)
      return true;

    bool matchedAnySubject = false;

    // The default compartment only matches the glob pattern "*".
    for (const auto &rule : rules) {
      // Check the subject.
      if (!rule.subject.isTrivialMatchAll()) {
        if (c.isDefault() || !rule.subject.match(c.name))
          continue;
      }
      matchedAnySubject = true;

      // Check the objects.
      bool matches = false;
      for (const auto &glob : rule.compartments) {
        if (glob.isTrivialMatchAll()) {
          matches = true;
          break;
        }
        if (!target.isDefault() && glob.match(target.name)) {
          matches = true;
          break;
        }
      }
      if (!matches)
        continue;

      if (p(rule.permissions))
        return true;
    }
    if (matchedAnySubject)
      return false;
    else
      return true;
  }

private:
  std::vector<ParsedAcl> rules;
} acls;

class CompartmentLookup {
public:
  bool addPattern(StringRef glob, Compartment &c) {
    Expected<GlobPattern> GlobOrErr = GlobPattern::create(glob);
    if (!GlobOrErr) {
      error(toString(GlobOrErr.takeError()));
      return false;
    }
    matches.emplace_back(std::make_pair(std::move(*GlobOrErr), &c));
    return true;
  }

  Expected<Compartment &> findMatch(StringRef name) const {
    Compartment *current = defaultCompart;

    for (const auto &p : matches) {
      if (!p.first.match(name))
        continue;

      if (current == p.second)
        continue;
      if (current != defaultCompart)
        return make_error<StringError>("assigned to compartment " +
                                           current->name + " and " +
                                           p.second->name,
                                       errc::invalid_argument);
      current = p.second;
    }
    return *current;
  }

private:
  std::vector<std::pair<GlobPattern, Compartment *>> matches;
};

// A disjoint set union of input sections is implemented by having a
// std::unordered_map<> map input section pointers to a parent input section.  A
// std::map<> maps tree root input sections to a list of all set members.
typedef std::list<InputSectionBase *> SectionList;

class SectionDSU {
  typedef std::map<InputSectionBase *, SectionList> setMap;

public:
  class iterator {
  public:
    explicit iterator(setMap &sets, bool start) {
      end = sets.end();
      if (start) {
        it = next(sets.begin());
      } else {
        it = end;
      }
    }

    iterator &operator++() {
      it = next(++it);
      return *this;
    }
    iterator operator++(int) {
      iterator retval = *this;
      ++(*this);
      return retval;
    }
    bool operator==(iterator other) const { return it == other.it; }
    bool operator!=(iterator other) const { return it != other.it; }
    SectionList &operator*() const { return it->second; }

  private:
    setMap::iterator next(setMap::iterator it) {
      while (it != end && it->second.empty())
        it++;
      return it;
    }

    setMap::iterator it;
    setMap::iterator end;
  };

  iterator begin() { return iterator(sets, true); }
  iterator end() { return iterator(sets, false); }

  void makeSet(InputSectionBase *s) {
    parents.emplace(s, s);
    sets.emplace(s, std::initializer_list<InputSectionBase *>({s}));
  }

  InputSectionBase *findSet(InputSectionBase *s) {
    if (parents[s] == s)
      return s;
    return parents[s] = findSet(parents[s]);
  }

  void unionSets(InputSectionBase *a, InputSectionBase *b) {
    a = findSet(a);
    b = findSet(b);
    if (a == b)
      return;

    if (std::less<InputSectionBase *>()(b, a))
      std::swap(a, b);

    SectionList &aList = sets[a];
    SectionList &bList = sets[b];
    aList.splice(aList.end(), bList);
    parents[b] = a;
  }

private:
  std::unordered_map<InputSectionBase *, InputSectionBase *> parents;
  setMap sets;
};

static void addCompartment(StringRef name) {
  compartments.emplace_back();
  Compartment &newCompart = compartments.back();
  newCompart.name = name;
  newCompart.suffix = "." + name.str();
}

static Compartment *findCompartment(StringRef name) {
  if (name.empty())
    return defaultCompart;
  for (Compartment &c : compartments) {
    if (c.name.compare(name) == 0)
      return &c;
  }
  return nullptr;
}

// Support both "subject": { "name": "foo"} and "subject": "foo"
static bool parseSubject(const json::Value *E, std::string &Out,
                         json::Path P) {
  if (!E) {
    P.report("missing value");
    return false;
  }
  switch (E->kind()) {
  case json::Value::String:
    return fromJSON(*E, Out, P);
  case json::Value::Object: {
    std::map<std::string, std::string> values;
    if (!fromJSON(*E, values, P))
      return false;
    auto it = values.find("name");
    if (it == values.end()) {
      P.field("name").report("missing value");
      return false;
    }
    Out = it->second;
    return true;
  }
  default:
    P.report("expected object or string");
    return false;
  }
}

static bool parsePermissions(const json::Value *E, CompartmentPermissions &Out,
                             json::Path P) {
  if (!E) {
    P.report("missing value");
    return false;
  }

  std::string perms;
  if (!fromJSON(*E, perms, P))
    return false;

  if (perms.empty()) {
    P.report("invalid permissions");
    return false;
  }

  for (char c : perms) {
    switch (c) {
    case 'r':
      Out.read = true;
      break;
    case 'w':
      Out.write = true;
      break;
    case 'x':
      Out.execute = true;
      break;
    default:
      P.report("invalid permissions");
      return false;
    }
  }
  return true;
}

// Support "object": { "name": "foo", "type": "symbol" }
static bool parseObject(const json::Value &E, CompartmentAcl &Out,
                        json::Path P)
{
  llvm::json::ObjectMapper O(E, P);
  std::string name, type;
  if (!(O && O.map("name", name) && O.map("type", type)))
    return false;
  if (type == "symbol") {
    Out.symbols.push_back(name);
    return true;
  }
  if (type == "compartment") {
    Out.compartments.push_back(name);
    return true;
  }
  P.field("type").report("invalid value");
  return false;
}

// Parse { ..., "symbols": [...], "compartments": [...] }
static bool parseObjects(const json::Value &E, CompartmentAcl &Out,
                         json::Path P)
{
  llvm::json::ObjectMapper O(E, P);
  if (!(O && O.mapOptional("symbols", Out.symbols) &&
        O.mapOptional("compartments", Out.compartments)))
    return false;
  if (Out.symbols.empty() && Out.compartments.empty()) {
    P.report("no rule objects specified");
    return false;
  }
  return true;
}

static bool fromJSON(const json::Value &E, CompartmentAcl &Out,
                     json::Path P) {
  const json::Object *O = E.getAsObject();
  if (!O) {
    P.report("expected object");
    return false;
  }

  if (!parseSubject(O->get("subject"), Out.subject, P.field("subject")))
    return false;

  if (!parsePermissions(O->get("permissions"), Out.permissions,
                        P.field("permissions")))
    return false;

  const json::Value *objE = O->get("object");
  if (objE) {
    if (O->get("compartments") || O->get("symbols")) {
      P.report("cannot specify both \"object\" and \"symbols\" and/or \"compartments\"");
      return false;
    }

    return parseObject(*objE, Out, P.field("object"));
  }
  return parseObjects(E, Out, P);
}

static bool fromJSON(const json::Value &E, CompartmentMembers &Out,
                     json::Path P) {
  llvm::json::ObjectMapper O(E, P);
  return O && O.mapOptional("symbols", Out.symbols) &&
         O.mapOptional("files", Out.files);
}

static bool fromJSON(const json::Value &E, CompartmentPolicy &Out,
                     json::Path P) {
  llvm::json::ObjectMapper O(E, P);
  return O && O.map("compartments", Out.compartments) &&
    O.mapOptional("acls", Out.acls);
}

void readCompartmentPolicy(MemoryBufferRef mb) {
  Expected<CompartmentPolicy> policy =
      json::parse<CompartmentPolicy>(mb.getBuffer());
  if (!policy)
    fatal(Twine("failed to parse compartmentalization policy \"") +
          mb.getBufferIdentifier() + Twine("\": ") +
          toString(policy.takeError()));

  for (const auto &kv : policy->compartments) {
    if (findCompartment(kv.first) != nullptr)
      continue;
    addCompartment(kv.first);
  }

  config->compartmentPolicies.emplace_back(std::move(*policy));
}

static std::string compartmentName(const Compartment &c) {
  if (c.isDefault())
    return "the default compartment";
  else
    return "compartment " + toString(c.name);
}

static std::string isecName(const InputSectionBase *s) {
  return "input section " + toString(s->file->getName()) + ":" +
         toString(s->name);
}

static std::string symbolName(const Symbol *sym) {
  if (sym->getName().empty())
    return "local symbol";
  else
    return "symbol " + toString(sym->getName());
}

static Compartment &
compartmentForSection(const InputSectionBase *s,
                      const CompartmentLookup &symbolLookup) {
  if (s->file == nullptr)
    return *defaultCompart;

  InputFile *f = s->file;
  Symbol *firstSym = nullptr;
  Compartment *current = defaultCompart;
  bool hasError = false;
  std::vector<Symbol *> implicit_symbols;
  for (Symbol *b : f->getSymbols()) {
    if (Defined *d = dyn_cast<Defined>(b)) {
      if (d->section != s)
        continue;

      if (b->getName().empty())
        continue;

      Expected<Compartment &> symbolC = symbolLookup.findMatch(b->getName());
      if (!symbolC) {
        error("symbol " + b->getName() + " " + toString(symbolC.takeError()));
        hasError = true;
        continue;
      }

      if (&*symbolC == current)
        continue;

      // Allow unspecified symbols to follow other rules for their containing
      // section.
      if (symbolC->isDefault()) {
        implicit_symbols.emplace_back(d);
        continue;
      }

      if (!current->isDefault()) {
        error(isecName(s) + " assigned to " + compartmentName(*current) +
              " by " + symbolName(firstSym) + " and " +
              compartmentName(*symbolC) + " by " + symbolName(b));
        hasError = true;
      } else {
        current = &*symbolC;
        firstSym = b;
      }
    }
  }
  if (hasError)
    exitLld(1);

  // Finally, if a compartment was assigned by a subset of symbols, note any
  // symbols that inherited this compartment.
  if (config->verboseCompartmentalization && current != nullptr) {
    for (Symbol *b : implicit_symbols) {
      if (!b->includeInDynsym())
        continue;
      message("note: " + symbolName(b) + " implicitly assigned to " +
              compartmentName(*current));
    }
  }

  return *current;
}

// Returns true for sections that can be assigned to a compartment
static bool canCompartmentalize(const InputSectionBase *s) {
  return s->name.startswith(".text") || s->name.startswith(".rodata") ||
         s->name.startswith(".data") || s->name.startswith(".bss");
}

// Returns a pointer to an exported symbol if a section contains exported
// symbols.  This is not perfect as it is called before relocations are scanned.
static Symbol *firstExportedSymbol(const InputSectionBase *s) {
  InputFile *f = s->file;
  for (Symbol *b : f->getSymbols()) {
    if (Defined *d = dyn_cast<Defined>(b)) {
      if (d->section != s)
        continue;

      if (!b->includeInDynsym())
        continue;

      return b;
    }
  }
  return nullptr;
}

static void checkDefaultCompartment() {
  bool valid = true;
  if (config->noDefaultCompartment) {
    for (InputSectionBase *s : ctx.inputSections) {
      if (s->file == nullptr || (s->flags & ELF::SHF_ALLOC) == 0)
        continue;

      if (!canCompartmentalize(s))
        continue;

      if (s->compartment == 0) {
        error(isecName(s) + " not assigned to a compartment");
        valid = false;
      }
    }
    if (!valid)
      exitLld(1);
  }
}

template <class ELFT, class RelTy>
static void scanRelocations(InputSectionBase *sec, ArrayRef<RelTy> rels,
                            SectionDepends &depends) {
  const Compartment &c = sec->getCompartment();
  for (const auto &rel : rels) {
    Symbol &sym = sec->getFile<ELFT>()->getRelocTargetSym(c, rel);
    if (sym.isUndefined())
      continue;

    Defined *d = dyn_cast<Defined>(&sym);
    if (d == nullptr)
      continue;

    InputSectionBase *tsec = static_cast<InputSectionBase *>(d->section);
    if (tsec == nullptr)
      continue;

    // Ignore self-dependencies.
    if (tsec == sec)
      continue;

    uint64_t offset = rel.r_offset;
    if (offset == uint64_t(-1))
      continue;

    RelType type = rel.getType(config->isMips64EL);
    const uint8_t *loc = sec->content().begin() + offset;
    RelExpr expr = target->getRelExpr(type, sym, loc);
    if (expr == R_NONE)
      continue;

    SectionDeps &sdeps = depends[tsec];
    SectionKey key(sec, expr);
    if (sdeps.count(key) == 0) {
      sdeps.emplace(key, sym);
    }
  }
}

template <class ELFT>
static void scanRelocations(InputSectionBase *sec, SectionDepends &depends) {
  const RelsOrRelas<ELFT> rels = sec->template relsOrRelas<ELFT>();
  if (rels.areRelocsRel())
    scanRelocations<ELFT>(sec, rels.rels, depends);
  else
    scanRelocations<ELFT>(sec, rels.relas, depends);
}

static void duplicateSectionsForCompartments() {
  SmallVector<InputSectionBase *, 0> newSections;
  for (InputSectionBase *s : ctx.inputSections) {
    if (!canCompartmentalize(s) || s->compartment != 0 ||
        !MergeInputSection::classof(s) || firstExportedSymbol(s) != nullptr) {
      continue;
    }

    MergeInputSection *ms = cast<MergeInputSection>(s);
    for (Compartment &c : compartments) {
      if (c.isDefault())
        continue;
      newSections.push_back(ms->clone(c));
    }
  }

  ctx.inputSections.insert(ctx.inputSections.end(), newSections.begin(),
                           newSections.end());
}

void assignSectionsToCompartments() {
  if (compartments.size() == 1) {
    checkDefaultCompartment();
    return;
  }

  bool valid = true;
  CompartmentLookup fileLookup;
  CompartmentLookup symbolLookup;
  for (const auto &policy : config->compartmentPolicies) {
    for (const auto &kv : policy.compartments) {
      Compartment *c = findCompartment(kv.first);
      for (const auto &glob : kv.second.files) {
        valid &= fileLookup.addPattern(glob, *c);
      }
      for (const auto &glob : kv.second.symbols) {
        valid &= symbolLookup.addPattern(glob, *c);
      }
    }
    for (const auto &acl : policy.acls) {
      valid &= acls.addRule(acl);
    }
  }
  if (!valid)
    exitLld(1);

  // First, bind input object files to compartments using file patterns.  Note
  // that there is no global list of input files, so have to walk input sections
  // instead.
  InputFile *lastFile = nullptr;
  for (InputSectionBase *s : ctx.inputSections) {
    if (s->file == nullptr || s->file == lastFile)
      continue;
    lastFile = s->file;
    assert(s->file->compartment == 0);

    StringRef path = s->file->getName();
    StringRef scope = s->file->archiveName;
    StringRef scopedPath = path;
    std::string scopedStr;
    if (!scope.empty()) {
      scopedStr = (scope + ":" + path).str();
      scopedPath = scopedStr;
    }
    Expected<Compartment &> c = *defaultCompart;
    handleAllErrors(c.takeError());
    auto tryMatch = [&](StringRef s) -> bool {
      c = fileLookup.findMatch(s);
      if (!c) {
        error("input file " + scopedPath + " " + toString(c.takeError()));
        valid = false;
        return false;
      }
      return true;
    };

    // When matching, give precedence to full-path matches for the archive
    // name (for archive members) or file name (for standalone input files).

    // For archive members, require the pattern to include the name of the
    // archive with an optional colon-prefixed suffix of the member name.
    if (!scope.empty()) {
      // First, try to match a fully scoped <archive>:<member>.
      if (!tryMatch(scopedPath))
        continue;

      // Second, match on just the archive name.
      if (c->isDefault() && !tryMatch(scope))
        continue;

      // If the archive path is not a basename, try to match with a scope of
      // just the basename.
      if (c->isDefault() && llvm::sys::path::has_parent_path(scope)) {
        StringRef baseScope = llvm::sys::path::filename(scope);
        if (!tryMatch((baseScope + ":" + path).str()))
          continue;

        // Try to match just the archive basename.
        if (c->isDefault() && !tryMatch(baseScope))
          continue;
      }
    } else {
      // Prioritise matches with a full path.
      if (c->isDefault() && !tryMatch(path))
        continue;

      // If the path is not a basename, try to match on the basename.
      if (c->isDefault() && llvm::sys::path::has_parent_path(path) &&
          !tryMatch(llvm::sys::path::filename(path)))
        continue;
    }

    if (c->isDefault())
      continue;

    s->file->compartment = c->getNumber();
    if (config->verboseCompartmentalization)
      message("info: input file " + scopedPath + " matched to " +
              compartmentName(*c));
  }

  // Second, make a first pass assigning input sections to compartments based on
  // symbol patterns.  This also reports errors for conflicting assignments.
  for (InputSectionBase *s : ctx.inputSections) {
    if (!canCompartmentalize(s)) {
      continue;
    }

    Compartment *c = &compartmentForSection(s, symbolLookup);
    if (s->file != nullptr && s->file->compartment != 0) {
      Compartment &sc = compartments[s->file->compartment];
      if (c->isDefault())
        c = &sc;
      else if (&sc != c) {
        error("input file assigned to " + compartmentName(sc) +
              " but symbols in section " + s->name + " assigned to " +
              compartmentName(*c));
        valid = false;
        continue;
      }
    }
    if (c->isDefault())
      continue;

    if (config->verboseCompartmentalization)
      message("info: " + isecName(s) + " assigned to " + compartmentName(*c));
    s->compartment = c->getNumber();
  }
  if (!valid)
    exitLld(1);

  // Third, Duplicate SHF_MERGE sections not yet assigned to a compartment.
  duplicateSectionsForCompartments();

  // Fourth, build table of input section dependencies and add initial sets to
  // DSU used in fifth step.
  SectionDepends depends;
  SectionDSU dsu;
  for (InputSectionBase *s : ctx.inputSections) {
    if (s->file == nullptr || (s->flags & ELF::SHF_ALLOC) == 0)
      continue;

    if (s->name == ".eh_frame")
      continue;

    invokeELFT(scanRelocations, s, depends);
    dsu.makeSet(s);
  }

  // Fifth, for purecap CHERI, look for "hard" dependencies where an
  // input section is required to be contained within the PCC bounds
  // of another compartmentalized section.  These dependencies should
  // always be from .text sections against some other section.  This
  // repeats until no new sections are assigned.
  if (config->isCheriAbi) {
    for (;;) {
      bool assigned = false;
      for (const auto &kv : depends) {
        InputSectionBase *s2 = kv.first;
        const SectionDeps &sdeps = kv.second;

        CompartmentDeps cdeps;
        for (const auto &skv : sdeps) {
          RelExpr expr = skv.first.second;
          switch (expr) {
          case R_PC:
          case R_AARCH64_PAGE_PC:
            break;
          default:
            continue;
          }

          const InputSectionBase *s1 = skv.first.first;
          Compartment *c = &s1->getCompartment();
          if (cdeps.count(c) == 0)
            cdeps[c] = std::make_pair(s1, &skv.second);
        }
        if (cdeps.size() == 0)
          continue;

        if (cdeps.size() > 1) {
          std::string clist;
          for (const auto &cdep : cdeps) {
            Compartment &c = *cdep.first;
            const auto pair = cdep.second;
            const InputSectionBase *s1 = pair.first;
            const Symbol *sym = pair.second;

            clist += "\n\t" + toString(compartmentName(c)) +
                     " directly accesses " + toString(symbolName(sym)) +
                     " from " + toString(isecName(s1));
          }
          error(isecName(s2) + " required by multiple compartments:" + clist);
          valid = false;
          continue;
        }

        Compartment &c = *cdeps.begin()->first;
        if (c.getNumber() == s2->compartment)
          continue;

        const auto pair = cdeps.begin()->second;
        const InputSectionBase *s1 = pair.first;
        const Symbol *sym = pair.second;

        if (s2->compartment != 0) {
          error(symbolName(sym) + " assigned to " +
                compartmentName(s2->getCompartment()) +
                " is directly accessed by " + compartmentName(c) + " in " +
                isecName(s1));
          valid = false;
          continue;
        }

        if (!canCompartmentalize(s2)) {
          error(isecName(s2) + " containing " + symbolName(sym) +
                " directly accessed by " + compartmentName(c) + " in " +
                isecName(s1) + " cannot be compartmentalized");
          valid = false;
          continue;
        }

        Symbol *exported = firstExportedSymbol(s2);
        if (exported != nullptr) {
          error(isecName(s2) + " containing " + symbolName(sym) +
                " directly accessed by " + compartmentName(c) + " in " +
                isecName(s1) + " cannot be assigned due to exported " +
                symbolName(exported));
          valid = false;
          continue;
        }

        // Report multiple errors before exiting
        if (!valid)
          continue;

        if (config->verboseCompartmentalization)
          message("info: " + isecName(s2) + " assigned to implied " +
                  compartmentName(c) + " due to direct access of " +
                  symbolName(sym) + " in " + isecName(s1));
        s2->compartment = c.getNumber();
        assigned = true;
      }
      if (!valid)
        exitLld(1);
      if (!assigned)
        break;
    }
  }

  // Sixth, look for compartmentalizable sections not yet assigned to a
  // compartment that can be compartmentalized.  Start by using a disjoint set
  // union pattern to build sets of related input sections.  Note that edges
  // between sections that are already compartmentalized are ignored.  The goal
  // is to find sets of sections in the default compartment that are only used
  // by a single compartment.
  if (config->implicitCompartmentAssignment) {
    for (const auto &kv : depends) {
      InputSectionBase *s2 = kv.first;
      const SectionDeps &sdeps = kv.second;
      for (const auto &skv : sdeps) {
        InputSectionBase *s1 = skv.first.first;

        if (s1->compartment != 0 && s2->compartment != 0)
          continue;
        dsu.unionSets(s2, s1);
      }
    }

    for (SectionList &list : dsu) {
      // Ignore singleton sets.
      if (list.size() == 1) {
        if (config->verboseCompartmentalization) {
          InputSectionBase *s = list.front();
          if (s->compartment == 0 && canCompartmentalize(s)) {
            message("info: potential compartment:");
            message("\t" + isecName(s));
          }
        }
        continue;
      }

      if (config->verboseCompartmentalization) {
        std::set<InputSectionBase *> set;
        for (InputSectionBase *s : list)
          set.insert(s);
        list.clear();
        for (InputSectionBase *s : set)
          list.push_back(s);
      }

      // More than one compartment?
      Compartment *c = defaultCompart;
      bool multiple = false;
      bool anyDefault = false;
      for (InputSectionBase *s : list) {
        if (!canCompartmentalize(s))
          continue;
        if (s->compartment == 0) {
          anyDefault = true;
          continue;
        }
        if (c->isDefault()) {
          c = &s->getCompartment();
          continue;
        }
        if (c->getNumber() == s->compartment)
          continue;
        multiple = true;
        break;
      }

      if (multiple) {
        if (config->verboseCompartmentalization) {
          message("info: disjoint set spans multiple compartments:");
          for (InputSectionBase *s : list)
            if (canCompartmentalize(s))
              message("\t" + isecName(s) + " from " +
                      compartmentName(s->getCompartment()));
        }
        continue;
      }

      // Nothing to do if the sole compartment is the default compartment or all
      // of the input sections are already assigned.
      if (!anyDefault)
        continue;
      if (c == nullptr) {
        if (config->verboseCompartmentalization) {
          message("info: potential compartment:");
          for (InputSectionBase *s : list)
            if (canCompartmentalize(s))
              message("\t" + isecName(s));
        }
        continue;
      }

      // Don't assign anything if any of the input sections in the default
      // compartment contain exported symbols.
      bool exportedSym = false;
      for (InputSectionBase *s : list) {
        if (s->compartment == c->getNumber() || !canCompartmentalize(s))
          continue;

        Symbol *b = firstExportedSymbol(s);
        if (b != nullptr) {
          message("info: " + isecName(s) + " not assigned to implied " +
                  compartmentName(*c) + " due to exported " + symbolName(b));
          exportedSym = true;
        }
      }
      if (exportedSym)
        continue;

      if (config->verboseCompartmentalization)
        message("info: assigning disjoint set to " + compartmentName(*c) + ":");
      for (InputSectionBase *s : list) {
        if (s->compartment == c->getNumber() || !canCompartmentalize(s))
          continue;

        s->compartment = c->getNumber();
        if (config->verboseCompartmentalization)
          message("\t" + isecName(s));
      }
    }
  }

  checkDefaultCompartment();
}

static bool requireExec(const CompartmentPermissions &perms) {
  return perms.execute;
}

static bool requireAccess(const CompartmentPermissions &perms) {
  return perms.read || perms.write || perms.execute;
}

static bool requireWrite(const CompartmentPermissions &perms) {
  return perms.write;
}

void verifyExecSymbol(const Compartment &c, const InputSectionBase &sec,
                      const Symbol &sym, uint64_t off) {
  if (acls.empty() || acls.hasMatch(c, sym, requireExec))
    return;

  error("policy forbids executing " + toString(sym) + " from " +
        compartmentName(c) + getReferenceMessage(sec, sym, off));
}

void verifyAccessSymbol(const Compartment &c, const InputSectionBase &sec,
                        const Symbol &sym, uint64_t off) {
  if (acls.empty() || acls.hasMatch(c, sym, requireAccess))
    return;

  error("policy forbids accessing " + toString(sym) + " from " +
        compartmentName(c) + getReferenceMessage(sec, sym, off));
}

bool canWriteSymbol(const Compartment &c, const Symbol &sym) {
  return acls.empty() || acls.hasMatch(c, sym, requireWrite);
}

bool canWriteSection(const Compartment &c, const InputSectionBase *isec) {
  return acls.empty() || acls.hasMatch(c, isec->getCompartment(), requireWrite);
}

} // namespace elf
} // namespace lld
