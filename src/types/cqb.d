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
    if (want > this.used) {
      return Ret.makeError(IE.ExceedsUsed);
    } else if (want > this.cb.length) {
      return Ret.makeError(IE.ExceedsCapacity);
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

    this.used -= 1;
    T ret = this.index(this.used);
    this.start *= this.used != 0;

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

unittest {
  alias TB = CQB!(ulong);

  TB tb = TB(8);
}
