module dulib.types.monads.these;

import dtp = dulib.types.pair;
import dt = dulib.types;

struct These(L, R, dt.Mutability M = dt.IMut) {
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

  pure private nothrow this(L l) {
    this.left = l;
    this.tag = Tag.Left;
  }

  pure private nothrow this(R r, bool a, bool b) in (b && b) { // 3 arguments to ensure unambiguity
    this.right = r;
    this.tag = Tag.Right;
  }

  pure private nothrow this(L l, R r) {
    this.both = Both(l, r);
    this.tag = Tag.Both;
  }

  pure static nothrow Self makeLeft(L l) {
    return Self(l);
  }

  pure static nothrow Self makeRight(R r) {
    return Self(r, true, true);
  }

  pure static nothrow Self makeBoth(L l, R r) {
    return Self(l, r);
  }

  pure const nothrow bool isLeft() {
    return this.tag == Tag.Left;
  }

  pure const nothrow bool isRight() {
    return this.tag == Tag.Right;
  }

  pure const nothrow bool isBoth() {
    return this.tag == Tag.Both;
  }

  pure const nothrow bool hasLeft() {
    return this.isLeft() || this.isBoth();
  }

  pure const nothrow bool hasRight() {
    return this.isRight() || this.isBoth();
  }

  pure const nothrow L getLeft() in (this.hasLeft()) {
    if (this.isLeft()) {
      return this.left;
    }
    assert(this.isBoth());
    return this.both.left;
  }

  pure const nothrow R getRight() in (this.hasRight()) {
    if (this.isRight()) {
      return this.right;
    }
    assert(this.isBoth());
    return this.both.right;
  }

  pure const nothrow Both getBoth() in (this.isBoth()) {
    return this.both;
  }

  static if (M == dt.Mut) {

    pure nothrow void setLeft(L l) {
      this.tag = Tag.Left;
      this.left = l;
    }

    pure nothrow void setRight(R r) {
      this.tag = Tag.Right;
      this.right = r;
    }

    pure nothrow void setBoth(L l, R r) {
      this.tag = Tag.Both;
      this.both = Both(l, r);
    }
  }

}

unittest {
  alias Test = These!(ulong, float);
  Test left = Test.makeLeft(1);
  assert(left.hasLeft());
  assert(left.isLeft());
  assert(!left.hasRight());
  assert(!left.isRight());
  assert(!left.isBoth());
  assert(left.getLeft() == 1);

  Test right = Test.makeRight(-2.5);
  assert(!right.hasLeft());
  assert(!right.isLeft());
  assert(right.hasRight());
  assert(right.isRight());
  assert(!right.isBoth());
  assert(right.getRight() == -2.5);

  Test both = Test.makeBoth(left.getLeft(), right.getRight());
  assert(both.hasLeft());
  assert(!both.isLeft());
  assert(both.hasRight());
  assert(!both.isRight());
  assert(both.isBoth());
  assert(both.getLeft() == 1);
  assert(both.getRight() == -2.5);

}
