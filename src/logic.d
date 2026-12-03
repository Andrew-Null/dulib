module dulib.logic;

import st = std.traits;

import dtp = dulib.types.pair;
import dt = dulib.types;
import dtmo = dulib.types.monads.option;

pragma(inline, true);
pure bool imply(bool a, bool b) {
  if (a) return b;
  return true;
}

bool isUnittest() pure {
  version(unittest) return true;
  return false;
}

bool isVersion(string v)() pure {
  mixin("version(", v, ") return true;");
  return false;
}

private pure const(bool function()) isUT = &isVersion!("unittest");
static assert(isUT() == isUnittest());


pure T truthy(T)(bool b, T t, T f) {
  static if (st.isPointer!(T)) {
    static assert(T.sizeof == ulong.sizeof);
    //also branchless
    return cast(T)(((cast(ulong)t) * b) + ((cast(ulong)f) * !b));

//  } else static if (T.sizeof == ulong.sizeof) {
//    return cast(T)( ((cast(ulong)t) * b) + ((cast(ulong)f) * !b) );
//
//  } else static if (T.sizeof == uint.sizeof) {
//    return cast(T)(((cast(uint)t) * b) + ((cast(uint)f) * !b));

  } else {
    static assert(!st.isPointer!(T));
    static assert(ulong.sizeof == (T*).sizeof);
    //branchless
    return *cast(T*)((cast(ulong)(&t) * b) + (cast(ulong)(&f) * !b));
  }
}

version(unittest) {
  import dtp = dulib.types.pair;
  import dtmo = dulib.types.monads.option;
  import dt = dulib.types;

  T echo(T)(T v) {
    sio.writeln(v);
    return v;
  }
 }

unittest {
  import dtme = dulib.types.monads.either;

  assert(imply(false, false));
  assert(imply(false, true));
  assert(!imply(true, false));
  assert(imply(true, true));

  //Hopefully this is exhaustive enough
  assert(truthy(true, -5.0, 5.0) < -4.0);
  assert(truthy(false, -5.0, 5.0) > 4.0);

  assert(truthy(true, "true", "false") == "true");
  assert(truthy(false, "true", "false") == "false");

  assert(truthy(true, ["tr", "ue"], ["fal", "se"]) == ["tr", "ue"]);
  assert(truthy(false, ["tr", "ue"], ["fal", "se"]) == ["fal", "se"]);

  assert(truthy(true, 0.0, 5.0) == 0.0);

  alias Opt = dtmo.Option!(long);
  Opt a = Opt.make(-3);
  Opt b = Opt.make();
  Opt res1 = truthy(true, a, b);

  assert(res1.isSome());
  assert(res1.get() == -3);

  Opt res2 = truthy(false, a, b);
  assert(res2.isNone());

  alias Ei = dtme.Either!(long, double);
  Ei l = Ei.makeLeft(5);
  Ei r = Ei.makeRight(-5.0);
  Ei res3 = truthy(true, l, r);
  Ei res4 = truthy(false, l, r);

  assert(res3.isLeft());
  assert(res4.isRight());

  assert(res3.getLeft() == 5);
  assert(res4.getRight() == -5.0);

  assert(truthy(true, &l, &r) == &l);
  assert(truthy(false, &l, &r) == &r);

  assert(isUnittest());
}

private alias ReDuo = dtp.Duo!(bool, bool, "find", "ret", dt.IMut);
private alias ReduceType = dtmo.Option!(ReDuo, dt.IMut);
private alias RD = ReDuo;
private alias RT = ReduceType;
enum ReduceMode : ReduceType {
  And = RT.make(RD(false, false)),

  // might have nand and nor mixed up
  NAnd = RT.make(RD(false, true)),
  NOr = RT.make(RD(true, false)),

  Or = RT.make(RD(true, true)),

  NXor = RT.make() //homogenous
}

pure bool reduce(ReduceMode M)(bool[] ary) {
  static if (M.isSome()) {
    enum ReDuo cfg = M.get();
    foreach(b; ary) {
      if (b == cfg.find) return cfg.ret;
    }
    return !cfg.ret;
  } else {
    static assert(M == ReduceMode.NXor);
    bool and = true;
    bool or = false;
    foreach (b; ary) {
      and = and && b;
      or = or || b;
    }

    return and || !or;
  }
}
