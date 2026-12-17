module dulib.types.cqb;

import dtmo = dulib.types.monads.option;
import dtmr = dulib.types.monads.result;
import dtp = dulib.types.pair;
import dl = dulib.logic;

private alias ExpSig = ulong function(ulong) pure;

private pure ulong twice(ulong c) out(r; r > c) {
  return c << 1;
}

pure ulong step(ulong ssize = 64)(ulong c) out(r; dl.imply(ssize > 0, r > c)) {
  return c + ssize;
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

struct CirQueuelarBuffer(T) {
  private ulong start = 0, used = 0;
  private T[] cb;

  pure this(ulong initSize) {
    cb = new T[](initSize);
  }

  private pure ulong toCurDex(ulong want) in (want < cb.length) out(r; r < cb.length) {
    immutable ulong l = this.cb.length;
    immutable ulong offset = want + this.start;
    immutable bool over = offset > l;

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

  private pure ulong rem() {
    return this.cb.length - this.used;
  }

  pure dtmo.Option!(ulong) queue(T neo) {
    alias Ret = typeof(return);
    if (used == cb.length) {
      return Ret.make();
    }

    this.cb[this.toCurDex(this.used)] = neo;
    used += 1;
    return Ret.make(this.rem());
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

  pure Status report() {
    return Status(this.used, this.rem(), this.cb.length);
  }

  pure Status expand(ExpSig ef) out(r; r.capacity >= this.used) {
    immutable(ulong) neoCap = ef(this.cb.length);
    if (neoCap < this.used) {
      return this.report();
    }

    T[] neoBuf = new T[](neoCap);
    for (ulong dex = 0; dex < this.used; dex++) {
      neoBuf[dex] = this.index(dex);
    }
    this.cb = neoBuf;
    this.start = 0;

    return this.report();
  }

  alias push = queue;
  alias pop = dequeue;
}

alias CQB(T) = CirQueuelarBuffer!(T);

pure unittest {
  import sio = std.stdio;
  alias TB = CQB!(ulong);

  TB tb = TB(8);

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
}
