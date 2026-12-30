module dulib.types.monads.result;

import dt = dulib.types;
import dtme = dulib.types.monads.either;
private alias Eith = dtme.Either;

struct Result(O, E, dt.Mutability M = dt.IMut) {
  private alias Data = Eith!(O, E, M);
  private alias Self = Result!(O, E, M);
  Data data;

  private nothrow pure this(Data d) {
    this.data = d;
  }

  public static nothrow pure Self makeOkay(O o) {
    return Self(Data.makeLeft(o));
  }

  public static nothrow pure Self makeError(E e) {
    return Self(Data.makeRight(e));
  }

  public const nothrow pure bool isOkay() {return this.data.isLeft();}
  public const nothrow pure bool isError() {return this.data.isRight();}

  public const nothrow pure O getOkay()
      in(this.isOkay())
      {return this.data.getLeft();}

  public const nothrow pure E getError()
      in(this.isError())
      {return this.data.getRight();}

  static if (dt.isMut!(M)()) {
    public pure nothrow void setOkay(O o) {
      this.data.setLeft(o);
    }

    public pure nothrow void setError(E e) {
      this.data.setRight(e);
    }
  }
}

unittest {
  alias Res = Result!(int, float, dt.Mut);

  Res r = Res.makeOkay(2);
  assert(r.isOkay());
  assert(!r.isError());
  assert(r.getOkay() == 2);

  r.setError(1.0);
  assert(!r.isOkay());
  assert(r.isError());
  assert(r.getError() == 1.0);
}


unittest {
  alias Res = Result!(int, float, dt.IMut);

  Res o = Res.makeOkay(2);
  Res e = Res.makeError(1.0);

  assert(!(o.isError() || e.isOkay()));
  assert(o.isOkay() && e.isError());
}
