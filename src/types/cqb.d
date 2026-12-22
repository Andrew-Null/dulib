module dulib.types.cqb;

import dtmo = dulib.types.monads.option;
import dtmr = dulib.types.monads.result;
import dtp = dulib.types.pair;
import dl = dulib.logic;
import dt = dulib.types;

private alias ExpSig = ulong function(ulong) pure;
alias Size = dtmo.Option!(ulong);

private pure ulong twice(ulong c) out(r; r > c) {
  return c << 1;
}

pure ulong step(ulong ssize = 64)(ulong c) out(r; dl.imply(ssize > 0, r > c)) {
  return c + ssize;
}

public pure ExpandResult expandQueue(T, Size S = Size.make())(CirQueuelarBuffer!(T, S)* qb, ExpSig es = &twice) if (S.isNone()){
  if (qb == null) {
    return ExpandResult.NullPtr;
  }
  return CirQueuelarBuffer!(T).expand(qb, es);
}

struct Status {
  immutable(ulong) used, remaining, capacity;

  private pure this(ulong u, ulong r, ulong c) {
    this.used = u;
    this.remaining = r;
    this.capacity = c;
  }
}

enum IndexErr {
  ExceedsUsed, ExceedsCapacity
}

enum ExpandResult {
  NullPtr, MemErr, FuncErr, Success
}

private template CQBuffer(T, Size S) {
  static if (S.isSome()) {
    alias Out = T[S.get()];
  } else {
    static assert(S.isNone());
    alias Out = T[];
  }
}

/*
  Don't expect to do too many . . . collection data structures, as I imagine
  Phobos has that covered. Just felt implementing one of these

  Might do some of the more complicated ones (ie Red-Black or B tree) as a
  learning experience
*/
struct CirQueuelarBuffer(T, Size SIZE = Size.make()) {
  alias Self = CirQueuelarBuffer!(T);
  private ulong start = 0, used = 0;
  private CQBuffer!(T, SIZE).Out cb;

  static if (SIZE.isNone()) {
    pure this(ulong initSize) {
      cb = new T[](initSize);
    }
  }
  pure ulong getCapacity() {
    static if (SIZE.isSome()) {
      return SIZE.get();
    } else {
      return cb.length;
    }
  }

  private pure ulong toCurDex(ulong want)
  in (want < cb.length)
  out(r; r < cb.length) {
    //brancheless
    immutable ulong l = this.cb.length;
    immutable ulong offset = want + this.start;
    immutable bool over = offset >= l;

    return offset - (l * over);
  }

  private pure T index(ulong want) in (want < this.used){
    return this.cb[this.toCurDex(want)];
  }

  pure dtmr.Result!(T, IndexErr) get(ulong want) {
    alias Ret = typeof(return);
    alias IE = IndexErr;
    if (want >= this.cb.length) {
      return Ret.makeError(IE.ExceedsCapacity);
    }
    else if (want >= this.used) {
      return Ret.makeError(IE.ExceedsUsed);
    }
    return Ret.makeOkay(this.index(want));
  }

  pure ulong getRemaining() {
    return this.cb.length - this.used;
  }

  pure dtmo.Option!(ulong) enqueue(T neo) {
    alias Ret = typeof(return);
    if (used == cb.length) {
      return Ret.make();
    }

    this.cb[this.toCurDex(this.used)] = neo;
    used += 1;
    return Ret.make(this.getRemaining());
  }

  pure dtmo.Option!(T) dequeue() {
    alias Ret = typeof(return);
    if (used == 0) {
      return Ret.make();
    }

    T ret = this.index(this.start);
    this.used -= 1;
    this.start += 1;

    // branchless
    ulong mul = this.used != 0;
    assert((mul == 0) || (mul == 1));
    this.start *= mul; // reset start if used is zero
    assert(dl.imply(this.used == 0, this.start == 0));

    return Ret.make(ret);
  }

  pure ulong getUsed() {
    return this.used;
  }

  pure Status report() {
    return Status(this.getUsed(), this.getRemaining(), this.getCapacity());
  }

  static if (SIZE.isNone()) {
    static ExpandResult expand(Self* src, ExpSig ef) out(r; src.report().capacity >= src.report().used) {
      alias Ret = typeof(return);
      immutable(ulong) neoCap = ef(src.cb.length);
      if (neoCap <= src.used) {
        return ExpandResult.FuncErr;
      } else if (src == null) {
        return ExpandResult.NullPtr;
      }

      T[] neoBuf = [];
      try {
        neoBuf = new T[](neoCap);
      } catch (Error e) {
        return ExpandResult.MemErr;
      }

      for (ulong dex = 0; dex < src.used; dex++) {
        neoBuf[dex] = src.index(dex);
      }
      src.cb = neoBuf;
      src.start = 0;

      return ExpandResult.Success;
    }
  }

  alias push = enqueue;
  alias pop = dequeue;
}

alias CQB(T, Size S = Size.make()) = CirQueuelarBuffer!(T, S);
alias RingQueue(T, Size S = Size.make()) = CQB!(T, S);
alias RingBuffer(T, Size S = Size.make()) = CQB!(T, S);

unittest {
  import sio = std.stdio;
  alias TB = CQB!(ulong);

  TB tb = TB(8);
  assert(tb.used == 0);

  auto p1 = tb.push(0);
  assert(p1.isSome());
  assert(p1.get() == 7);

  auto g1 = tb.get(0);
  assert(g1.isOkay());
  assert(g1.getOkay() == 0);

  auto g2 = tb.get(1);
  assert(g2.isError());
  assert(g2.getError == IndexErr.ExceedsUsed);

  auto g3 = tb.get(9);
  assert(g3.isError());
  assert(g3.getError == IndexErr.ExceedsCapacity);

  auto p2 = tb.push(1);
  assert(p2.isSome());
  assert(p2.get() == 6);

  auto d1 = tb.pop();
  assert(d1.isSome());
  assert(d1.get() == 0);

  auto g4 = tb.get(0);
  assert(g4.isOkay());
  assert(g4.getOkay() == 1);

  ulong topush = 2;
  while (tb.report().remaining > 0) {
    auto sr = tb.report();
    auto q = tb.push(topush);
    assert(q.isSome());
    assert(q.get == (sr.remaining - 1));

    topush += 1;
  }

  Status or = tb.report();
  assert(or.remaining == 0);

  for (ulong dex = 0; dex < tb.report().capacity; dex++) {
    auto g = tb.get(dex);
    assert(g.isOkay());
    assert(g.getOkay() == (dex+1));
  }

  //For sake of tagging the prior testing as pure, might be worth splitting what
  //comes next into a different test block
  auto ocb = tb.cb;
  assert(expandQueue(&tb) == ExpandResult.Success);
  assert(ocb != tb.cb);
  Status er = tb.report();
  assert((or.capacity << 1) == er.capacity);
  assert(er == tb.report());

  assert(er.remaining > 0);
  assert(er.remaining == er.used); //Might become incorrect if I change default expansion function

  for (ulong dex = 0; dex < tb.report().used; dex++) {
    auto g = tb.get(dex);
    assert(g.isOkay());
    assert(g.getOkay() == (dex+1));
  }

}

unittest {
  import sio = std.stdio;
  alias TB = CQB!(ulong, Size.make(8));

  TB tb = TB();

  auto p1 = tb.push(0);
  assert(p1.isSome());
  assert(p1.get() == 7);

  auto g1 = tb.get(0);
  assert(g1.isOkay());
  assert(g1.getOkay() == 0);

  auto g2 = tb.get(1);
  assert(g2.isError());
  assert(g2.getError == IndexErr.ExceedsUsed);

  auto g3 = tb.get(9);
  assert(g3.isError());
  assert(g3.getError == IndexErr.ExceedsCapacity);

  auto p2 = tb.push(1);
  assert(p2.isSome());
  assert(p2.get() == 6);

  auto d1 = tb.pop();
  assert(d1.isSome());
  assert(d1.get() == 0);

  auto g4 = tb.get(0);
  assert(g4.isOkay());
  assert(g4.getOkay() == 1);

  ulong topush = 2;
  while (tb.report().remaining > 0) {
    auto sr = tb.report();
    auto q = tb.push(topush);
    assert(q.isSome());
    assert(q.get == (sr.remaining - 1));

    topush += 1;
  }

  Status or = tb.report();
  assert(or.remaining == 0);

  for (ulong dex = 0; dex < tb.report().capacity; dex++) {
    auto g = tb.get(dex);
    assert(g.isOkay());
    assert(g.getOkay() == (dex+1));
  }
}

