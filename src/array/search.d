module dulib.array.search;

import dt = dulib.types;
import dl = dulib.logic;
import dtmo = dulib.types.monads.option;

enum SearchMode {
  Once, First, Count, Nth, All, Contains
}

enum SearchTargeting {
  Single, Multi, Function, Delegate
}

enum SearchOutput {
  Index, Value
}

private template SOT(T, SearchOutput SO = SearchOutput.Index) {
  static if (SO == SearchOutput.Index) {
    alias Out = ulong;
  } else {
    alias Out = T;
  }
}


private template SearchOut(SearchMode SM, T, SearchOutput SO = SearchOutput.Index) {
  alias Output = SOT!(T, SO).Out;
  alias OptIndex =  dtmo.Option!(Output, dt.IMut);
  private alias SMT = SearchMode;
  static if (SM == SMT.Count) alias Out = Output;
  static if (SM == SMT.Contains) alias Out = bool;
  else static if
    ((SM == SMT.First) || (SM == SMT.Nth) || (SM == SMT.Once))
    alias Out = OptIndex;
  else static if (SM == SMT.All) alias Out = immutable(Output)[];
}

private template SearchTarget(T, SearchTargeting ST = SearchTargeting.Single, dt.Mutability AM = dt.Mut, dt.Purity P = dt.Pure) {
  alias Trgt = SearchTargeting;
  static if (ST == Trgt.Single) {
    alias Out = T;
  } else static if (ST == Trgt.Multi) {
    alias Out = dt.AsMut!(T[], AM).Out;
  } else static if (ST == Trgt.Function) {
    static if (P == dt.Purity.Pure) {
      alias Out = pure bool function(T);
    } else {
      alias Out = bool function(T);
    }
  } else {
    static assert(ST == Trgt.Delegate);
    static if (P == dt.Purity.Pure) {
      alias Out = pure bool delegate(T);
    } else {
      alias Out = bool delegate(T);
    }
  }

}

struct SearchConfig(T, SearchMode M = SearchMode.First,
                    SearchTargeting ST = SearchTargeting.Single,
                    SearchOutput SO = SearchOutput.Index,
                    dt.Mutability AM = dt.Mut,
                    dt.Purity P = dt.Purity.Pure) {
  alias Self = SearchConfig!(T, M, ST, SO, AM, P);
  alias BaseType = T;

  static alias Output = SOT!(T, SO).Out;

  static enum SearchOutput OUTPUT = SO;
  static enum SearchMode MODE = M;
  static enum SearchTargeting TARGETING = ST;
  static enum dt.Mutability MUTABILITY = AM;
  static enum dt.Purity PURITY = P;

  static assert(dl.imply(SO != SearchOutput.Index, ST != SearchTargeting.Single));
  static if (ST != SearchTargeting.Multi) {
    static alias Return = SearchOut!(M, T, SO).Out;
  } else {
    static alias Return = SearchOut!(M, T, SO).Out[];
  }

  alias InputArray = dt.AsMut!(T, AM).Out[];
  static if (ST == SearchTargeting.Multi) {
    alias INth = ulong[];
    enum INth DefaultNth = [];
  } else {
    alias INth = ulong;
    enum INth DefaultNth = 0;
  }

  alias InputTarget = SearchTarget!(T, ST, AM, P).Out;

  private static alias Remake(SearchMode m = M, SearchOutput so = SO, SearchTargeting st = ST, dt.Mutability am = M, dt.Purity p = P) = SearchConfig!(T, m, st, so, am, p);
  static alias ChangeType(Ty) = SearchConfig!(Ty, M, ST, SO, AM, P);
  static alias ChangeMode(SearchMode sm) = Remake!(sm, SO, ST, AM, P);
  static alias ChangeOutput(SearchOutput so) = Remake!(M, so, ST, AM, P);
  static alias ChangeTargeting(SearchTargeting st) = Remake!(M, SO, st, AM, P);
  static alias ChangeArrayMutability(dt.Mutability am) = Remake!(M, SO, ST, am, P);
  static alias ChangePurity(dt.Purity p) = Remake!(M, SO, ST, AM, p);

  static if (M != SearchMode.First) {
    alias FindFirst = Self.ChangeMode!(SearchMode.First);
  }

  static if (ST != SearchTargeting.Single) {
    alias SingleSearch = Self.ChangeTargeting!(SearchTargeting.Single);
  }

  static if (ST != SearchTargeting.Delegate) {
    alias DelegateSearch = Self.ChangeTargeting!(SearchTargeting.Delegate);
  }

  static if (ST != SearchTargeting.Multi) {
    alias MultiSearch = Self.ChangeTargeting!(SearchTargeting.Multi);

    static if (P == dt.Purity.Pure) {
      private static alias CheckSig = pure bool function(BaseType, InputTarget);
    } else {
      private static alias CheckSig = bool function(BaseType, InputTarget);
    }


  }

  static if (P == dt.Purity.Pure) {
    private enum string PURE_STR = "pure";
  } else {
    private enum string PURE_STR = "";
  }

  /*
    I want it known I hate this solution, but for whatever reason I couldn't get
    aliases and lambdas working as a way of specifying purity
    I even tried just mixing in the 'pure' keyword into the function signature,
    but alas that failed as well

    This is going to make any (hopefully strictly hypothetical) futue expansion
    and debugging more annoying

    Again not the solution I wanted, but the brute force solution that works
  */
  private enum string SRCH_FUNC_STR =  "Return searchFunc(InputArray ary, InputTarget target, INth nth = DefaultNth) in {
    static if (TARGETING != SearchTargeting.Multi) {
      static if (MODE != SearchMode.Nth) {
        assert(nth == 0); // Don't need it, don't touch it
      }
      // Could of done else opted to do separate if for explicitness/clarity
      static if (MODE == SearchMode.Nth) {
        assert(nth > 0, \"nth mode is one indexed\");
      }
    }

    static if (TARGETING == SearchTargeting.Multi){
      static assert(TARGETING == SearchTargeting.Multi);
      static if (MODE != SearchMode.Nth) {
        assert(nth == []); // Don't need it, don't touch it
      }

      static if (MODE == SearchMode.Nth) {
        assert(nth.length == target.length);
        foreach(n; nth) {
          assert(n > 0, \"nth mode is one indexed\");
        }
      }
    }
  } do {

    /*
      Pretty sure I could of reused the same loop, using condititonal
      compilation inside instead to have save some typing

      Sticking with this as it is
      A) already done
      B) Probably easier to read, with each version having its own block
        instead of them practically overlapping
    */

    alias Ret = Return;//typeof(return);
    alias getOut = getOutput!(BaseType, OUTPUT, MUTABILITY);

    static if (TARGETING == SearchTargeting.Multi && MODE != SearchMode.Nth) {
      Ret ret = [];

      foreach (trgt; target) {
        ret ~= Self.SingleSearch.searchFunc(ary, trgt);
      }
      return ret;
    } else static if (TARGETING == SearchTargeting.Multi && MODE == SearchMode.Nth) {
      Ret ret = [];
      foreach (i, trgt; target) {
        ret ~= arraySearch!(Self.SingleSearch)(ary, trgt, nth[i]);
      }
      return ret;
    } else {

      static assert(TARGETING != SearchTargeting.Multi);
      auto check = (BaseType elem, InputTarget target) {
        static if (ST == SearchTargeting.Single) {
          return elem == target;
        } else {
          return target(elem);
        }
      };

      static if (MODE == SearchMode.First) {
        foreach(i, elem; ary) {
          static assert(ST != SearchTargeting.Multi);
          if (check(elem, target)) {
            return Ret.make(getOut(&ary, i));
          }
        }
        return Ret.make();
      } else static if (MODE == SearchMode.Once) {
        ulong index = ulong.max; // By the time this doesn't work, you have bigger issues
        assert(index > ary.length);

        foreach (i, elem; ary) {
          if (check(elem, target)) {
            if (index < ary.length) {
              return Ret.make();
            }
            index = i;
          }
        }
        if (index < ary.length) {
          return Ret.make(getOut(&ary, index));
        }
        return Ret.make();
      } else static if (MODE == SearchMode.Count) {
        ulong ret = 0;
        foreach(elem; ary) {
          ret += check(elem, target);
        }
        return ret;
      } else static if (MODE == SearchMode.Nth) {
        foreach (i, elem; ary) {
          nth -= check(elem, target);
          if (nth == 0) {
            return Ret.make(getOut(&ary, i));
          }
        }
        return Ret.make();
      } else static if (MODE == SearchMode.All) {
        Ret ret = [];
        foreach (i, elem; ary) {
          if (check(elem, target)) {
            ret ~= getOut(&ary, i);
          }
        }
        return ret;
      } else static if (MODE == SearchMode.Contains) {
        foreach (elem; ary) {
          if (check(elem, target)) {
            return true;
          }
        }
        return false;
      } else {
        static assert(false);
      }

    }
  }";
  mixin("static " ~ PURE_STR ~ " " ~ SRCH_FUNC_STR);
}

private SOT!(T, SO).Out getOutput(T, SearchOutput SO, dt.Mutability M)(dt.AsMut!(T, M).Out[]* ary, ulong index) {
  static if (SO == SearchOutput.Index) {
    return index;
  } else {
    static assert(SO == SeachOutput.Value);
    return ary*[index];
  }
}


pure CFG.Return arraySearch(CFG)(CFG.InputArray ary, CFG.InputTarget target, CFG.INth nth = CFG.DefaultNth) if (CFG.PURITY == dt.Purity.Pure) {
  static assert(CFG.mangleof == SearchConfig!(CFG.BaseType, CFG.MODE, CFG.TARGETING, CFG.OUTPUT, CFG.MUTABILITY, CFG.PURITY).mangleof);
  return CFG.searchFunc(ary, target, nth);
}

CFG.Return arraySearch(CFG)(CFG.InputArray ary, CFG.InputTarget target, CFG.INth nth = CFG.DefaultNth) if (CFG.PURITY != dt.Purity.Pure) {
  static assert(CFG.mangleof == SearchConfig!(CFG.BaseType, CFG.MODE, CFG.TARGETING, CFG.OUTPUT, CFG.MUTABILITY, CFG.PURITY).mangleof);
  return CFG.searchFunc(ary, target, nth);
}

pure unittest {
  alias search(cfg) = arraySearch!(cfg);

  alias Once = SearchConfig!(ulong, SearchMode.Once, SearchTargeting.Multi);
  alias First = Once.ChangeMode!(SearchMode.First);
  alias Count = Once.ChangeMode!(SearchMode.Count);
  alias Nth = Once.ChangeMode!(SearchMode.Nth);
  alias All = Once.ChangeMode!(SearchMode.All);
  alias Contains = Once.ChangeMode!(SearchMode.Contains);

  enum string[] mangles = [Once.mangleof, First.mangleof, Count.mangleof, Nth.mangleof, All.mangleof, Contains.mangleof];
  foreach(i, mang; mangles) {
    alias all = search!(SearchConfig!(string, SearchMode.All, SearchTargeting.Single));
    auto matches = all(mangles, mang);
    assert(matches.length == 1);
    assert(matches[0] == i);
  }

  alias count = search!(Count);
  alias scount = search!(Count.SingleSearch);
  alias sall = search!(All.SingleSearch);
  alias contains = search!(Contains);

  ulong[] test = [6, 1, 6, 2, 2, 6, 3, 3, 3, 6, 4, 4, 4, 4, 6, 5, 5, 5, 5, 5, 6];
  ulong[] set = [1, 2, 3, 4, 5, 6];

  auto cont = contains(test, set);
  foreach(c; cont) {
    assert(c);
  }

  foreach(cnt; set) {
    assert(scount(test, cnt) == cnt);
    assert(sall(test, cnt).length == cnt);
  }

  auto counted = count(test, set);
  foreach(num; set) {
    assert(counted[num-1] == num);
  }

  // Might not be tested, but at least being initialized
  alias once = search!(Once);
  alias first = search!(First);
  alias nth = search!(Nth);
  alias all = search!(All);

  // Given multi searches 'map' Single searches not as much testing
  // needed

  alias NewType = Once.ChangeType!(string);
}

pure unittest {
  alias search(cfg) = arraySearch!(cfg);

  alias Once = SearchConfig!(ulong, SearchMode.Once);
  alias First = SearchConfig!(ulong, SearchMode.First);
  alias Count = SearchConfig!(ulong, SearchMode.Count);
  alias Nth = SearchConfig!(ulong, SearchMode.Nth);
  alias All = SearchConfig!(ulong, SearchMode.All);
  alias Contains = SearchConfig!(ulong, SearchMode.Contains);

  alias once = search!(Once);
  alias first = search!(First);
  alias count = search!(Count);
  alias nth = search!(Nth);
  alias all = search!(All);
  alias contains = search!(Contains);

  enum ulong[] test = [5, 1, 5, 2, 2, 5, 3, 3, 3, 5, 4, 4, 4, 4, 5];

  for (ulong cnt = 1; cnt <= 5; cnt++) {
    assert(count(test, cnt) == cnt);
    assert(all(test, cnt).length == cnt);

  }

  for (ulong val = 0; val < test.length; val++) {
    assert((count(test, val) > 0) == contains(test, val));
  }

  auto o1 = once(test, 1);
  auto f1 = first(test, 1);
  auto n1 = nth(test, 1, 1);
  assert(o1.isSome() && f1.isSome() && n1.get());
  assert((o1.get() == 1) && (o1.get() == f1.get()) && (o1.get() == n1.get()));

  for (ulong cnt = 2; cnt <= 5; cnt++) {
    auto o = once(test, cnt);
    auto f = first(test, cnt);
    auto n = nth(test, cnt, 1);
    auto np = nth(test, cnt, 2);

    assert(o.isNone);
    assert(f.isSome() && n.isSome() && np.isSome());
    assert(f.get() == n.get());
    assert(n.get() < np.get());
    assert(((np.get() == (n.get() + 1)) && (cnt != 5)) ^ ((np.get() == n.get() + 2) && (cnt == 5)));
  }

  assert(count(test, 6) == 0);
  assert(first(test, 6).isNone());
  assert(once(test, 6).isNone());
  assert(nth(test, 6, 1).isNone());
  assert(all(test, 6) == []);

}

pure unittest {
  alias search(cfg) = arraySearch!(cfg);

  alias Once = SearchConfig!(ulong, SearchMode.Once, SearchTargeting.Delegate);
  alias First = Once.ChangeMode!(SearchMode.First);
  alias Count = Once.ChangeMode!(SearchMode.Count);
  alias Nth = Once.ChangeMode!(SearchMode.Nth);
  alias All = Once.ChangeMode!(SearchMode.All);
  alias Contains = Once.ChangeMode!(SearchMode.Contains);


  pure bool targeting(ulong elem) {
    return elem >= 8;
  }

  enum ulong[] data = [0, 1, 2, 3, 4, 5, 6, 7, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15, 0, 16];
  immutable(ulong) cnt = search!(Count)(data, &targeting);
  assert(cnt == 9);

  immutable(ulong)[] dexes = search!(All)(data, &targeting);
  assert(dexes.length == cnt);
  foreach(dex;dexes) {
    assert(targeting(dex));
    assert((dex & 1) == 0);
  }
}

pure unittest {
  alias search(cfg) = arraySearch!(cfg);

  alias Once = SearchConfig!(ulong, SearchMode.Once, SearchTargeting.Delegate).ChangePurity!(dt.Purity.Impure);
  alias First = Once.ChangeMode!(SearchMode.First);
  alias Count = Once.ChangeMode!(SearchMode.Count);
  alias Nth = Once.ChangeMode!(SearchMode.Nth);
  alias All = Once.ChangeMode!(SearchMode.All);
  alias Contains = Once.ChangeMode!(SearchMode.Contains);


  pure bool ptargeting(ulong elem) {
    return elem >= 8;
  }


  bool targeting(ulong elem) {
    return elem >= 8;
  }


  enum ulong[] data = [0, 1, 2, 3, 4, 5, 6, 7, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15, 0, 16];

  //should each fail to compile for different reasons
  //immutable(ulong) cnt = search!(Count)(data, &ptargeting);
  //immutable(ulong) cnt = search!(Count)(data, &targeting);
}
