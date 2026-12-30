module dulib.types.monads.either;

import dt = dulib.types;

private enum EiTag {
  Left, Right
}

private union Eion(L, R, dt.Mutability M) {
  dt.AsMut!(L, M).Out left;
  dt.AsMut!(R, M).Out right;
}

struct Either(L, R, dt.Mutability M = dt.IMut) {
  dt.AsMut!(EiTag, M).Out tag;
  Eion!(L, R, M) data;
  private alias Self = Either!(L, R, M);

  private nothrow pure this(L l, EiTag tag) in(tag == EiTag.Left) {
    this.tag = EiTag.Left;
    this.data.left = cast(dt.AsMut!(L, M).Out)l;
  }

  private nothrow pure this(R r) {
    this.tag = EiTag.Right;
    this.data.right = cast(dt.AsMut!(R, M).Out)r;
  }

  public static nothrow pure Self makeLeft(L l) {
    return Self(l, EiTag.Left);
  }

  public static nothrow pure Self makeRight(R r) {
    return Self(r);
  }

  public const pure nothrow bool isLeft() {
    return this.tag == EiTag.Left;
  }

  public const pure nothrow bool isRight() out(r; r != this.isLeft()) {
    return this.tag == EiTag.Right;
  }

  nothrow const public pure L getLeft() in(this.isLeft()) {
    return cast(L)this.data.left;
  }

  public const nothrow pure R getRight() in(this.isRight()) {
    return cast(R)this.data.right;
  }

  static if (dt.isMut!(M)()) {
    public pure nothrow void setLeft(L l) {
      this.data.left = l;
      this.tag = EiTag.Left;
    }

    public pure nothrow void setRight(R r) {
      this.data.right = r;
      this.tag = EiTag.Right;
    }
  }

}

unittest {
  alias Eith = Either!(int, float, dt.Mut);

  Eith e = Eith.makeLeft(2);
  assert(e.isLeft());
  assert(!e.isRight());
  assert(e.getLeft() == 2);

  e.setRight(1.0);
  assert(!e.isLeft());
  assert(e.isRight());
  assert(e.getRight() == 1.0);
}

unittest {
  alias Eith = Either!(int, float, dt.Const);
  Eith l = Eith.makeLeft(2);
  Eith r = Eith.makeRight(4.5);
  assert(l.isLeft());
  assert(r.isRight());
  int two = l.getLeft();
  float four = r.getRight;

}

unittest {
  alias Eith = Either!(int, float, dt.IMut);
  Eith l = Eith.makeLeft(2);
  Eith r = Eith.makeRight(4.5);
  assert(l.isLeft());
  assert(r.isRight());
  int two = l.getLeft();
  float four = r.getRight;

}
