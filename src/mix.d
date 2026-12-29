module dulib.mix;

struct Member {
  immutable(string) ty;
  immutable(string) name;

  private pure nothrow this(string t, string n) {
    this.ty = t;
    this.name = n;
  }

  static pure nothrow immutable(Member) make(T)(string n) {
    return Member(T.stringof, n);
  }

  const pure nothrow immutable(string) mix(string defArg = "") {
    if (defArg == "") {
      return ty ~ " " ~ name ~ ";";
    }
    return ty ~ " " ~ name ~ " = " ~ defArg ~ ";";
  }
}
alias Variable = Member;

unittest {
  enum string tomix = Member.make!(int)("avar").mix();
  mixin(tomix);
  assert(avar == 0);
  avar = 5;
  assert(avar == 5);

  enum string tm = Member.make!(bool)("var2").mix("true");
  mixin(tm);
  assert(var2);
  var2 = !var2;
  assert(!var2);
}
