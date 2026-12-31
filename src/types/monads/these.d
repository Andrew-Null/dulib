module dulib.types.monads.these;

import dtp = dulib.types.pair;
import dt = dulib.types;

struct These(L, R, dt.Mutability M = dt.Const) {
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

  private this(R r) {
    this.right = r;
    this.tag = Tag.Right;
  }

  private this(L l, R r) {
    this.both = Both(l, r);
    this.tag = Tag.Both;
  }

}

unittest {
  alias Test = These!(ulong, float);
}
