module dulib.mix;

struct Member {
  immutable(string) ty;
  immutable(string) name;

  private pure nothrow this(string t, string n) {
    this.ty = t;
    this.name = n;
  }

  pure nothrow immutable(Member) make(T)(string n) {
    return Member(T.stringof, n);
  }

  pure nothrow immutable(string) mix(string defArg = "") {
    if (defArg == "") {
      return ty ~ " " ~ name ~ ";";
    }
    return ty ~ " " ~ name ~ " = " ~ defArg ~ ";";
  }
}
