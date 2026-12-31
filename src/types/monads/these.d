module dulib.types.monads.these;

import dtp = dulib.types.pair;
import dt = dulib.types;

struct These(L, R, dt.Mutability M = dt.Const) {
  alias Self = These!(L, R, M);

  enum Tag {
    Left, Right, Both
  }
  alias Left = dt.AsMut!(L, M).Out;
  alias Right = dt.AsMut!(R, M).Out;
  alias Both = dtp.Duo!(L, R, "left", "right", M);

  private dt.AsMut!(Tag, M).Out tag;
  private union {
    Left left;
    Right right;
    Both both;
  };

  private this(L l) {
    this.left = l;
    this.tag = Tag.Left;
  }

  private this(R r, bool a, bool b) in (b && b) { // 3 arguments to ensure unambiguity
    this.right = r;
    this.tag = Tag.Right;
  }

  private this(L l, R r) {
    this.both = Both(l, r);
    this.tag = Tag.Both;
  }

  Self makeLeft(L l) {
    return Self(l);
  }

  Self makeRight(R r) {
    return Self(r, true, true);
  }

  Self makeBoth(L l, R r) {
    return Self(l, r);
  }

  bool isLeft() {
    return this.tag == Tag.Left;
  }

  bool isRight() {
    return this.tag == Tag.Right;
  }

  bool isBoth() {
    return this.tag == Tag.Both;
  }

  bool hasLeft() {
    return this.isLeft() || this.isBoth();
  }

  bool hasRight() {
    return this.isRight() || this.isBoth();
  }

  L getLeft() in (this.hasLeft()) {
    if (this.isLeft()) {
      return this.left;
    }
    assert(this.isBoth());
    return this.both.left;
  }

  R getRight() in (this.hasRight()) {
    if (this.isRight()) {
      return this.right;
    }
    assert(this.isBoth());
    return this.both.right;
  }

}

unittest {
  alias Test = These!(ulong, float);
}
