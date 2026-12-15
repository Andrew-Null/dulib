module dulib.logging.sync;

/*
  Enums vs strings is a matter of safety and confidence vs flexibility at least
  for the moment I think I am landing on the side of flexibility

  Ranging fromm truly dynamic categories to even given loggers being
  interchangeable

  So for the moment I will leave this here
*/

import sio = std.stdio;
import sf = std.file;
import sds = std.datetime.systime;
import ss = std.string;
import st = std.traits;

import das = dulib.array.search;
import dtp = dulib.types.pair;
import dtf = dulib.types.filesystem;
import dtmo = dulib.types.monads.option;
import dl = dulib.logic;
import dtmm = dulib.types.monads.maybeith;
import dt = dulib.types;
import dg = dulib.logging;

private alias Stamp = dg.Stamp;

struct Log {
  private alias OStamp = dtp.Duo!(ulong, ulong, "category", "all");
  private alias LStamp = dtmm.MaybEith!(dg.UnixStamp.TStamp, OStamp);

  invariant {
    if (this.stamp.isRight()) {
      OStamp os = this.stamp.getRight();
      assert(os.all >= os.category);
    }
  }

  immutable(string) log;
  immutable(LStamp) stamp;

  pure private this(string l, ulong c, ulong a) in (a >= c) {
    this.log = l;
    this.stamp = LStamp.makeRight(OStamp(c, a));
  }

  pure private this(string l, dg.UnixStamp us) {
    this.log = l;
    this.stamp = LStamp.makeLeft(us.time);
  }

  pure private this(string l) {
    this.log = l;
    this.stamp = LStamp.makeNeither();
  }

  const pure string format(string cat) {
    if (this.checkStampType(Stamp.None)) {
      return ss.format("%s: %s", cat, this.log);
    } else if (this.checkStampType(Stamp.Time)) {
      return ss.format("%s (%u): %s", cat, this.stamp.getLeft(), this.log);
    } else {
      assert(this.checkStampType(Stamp.Order));
      OStamp ostamp = this.stamp.getRight();
      return ss.format("%s (%u %u): %s", cat, ostamp.all, ostamp.category, this.log);
    }
  }

  const pure bool checkStampType(Stamp exp) {
    final switch (exp) {
      case Stamp.None: return this.stamp.isNeither();
      case Stamp.Time: return this.stamp.isLeft();
      case Stamp.Order: return this.stamp.isRight();
    }

  }
}

class Logger(ID) {
  alias LogPair = dtp.Duo!(ulong, Log[], "cfg", "logs", dt.Mut);
  alias Logs = LogPair[ID];

  static enum ID_CNT = st.EnumMembers!(ID).length;

  Logs logs;
  dg.LogCategory!(ID)[ID_CNT] cats;
  ulong[] orderTracker;
  immutable(string function(ID) pure) idStr = &defaultConverter;

  static pure string defaultConverter(ID i) {
    final switch(i) {
      static foreach(e; st.EnumMembers!(ID)) {
        case e: return e.stringof;
      }
    }
  }


  pure ulong orderSum() {
    ulong ret = this.orderTracker[0];
    for(ulong dex = 1; dex < cats.length; dex++) {
      ret += this.orderTracker[dex];
    }

    return ret;
  }

  invariant {
    static assert(is(ID == enum));
    assert(this.cats.length == this.orderTracker.length);

    foreach(i, cat; this.cats) {
      foreach(log; this.logs[cat.id].logs) {
        assert(log.checkStampType(this.cats[i].stamp));
      }

      assert(this.logs[cat.id].cfg == i); // should remain synced
    }
  }

  private static pure Logs initLogs() {
    Logs ret;
    foreach (dex, cat; st.EnumMembers!(ID)) {
      ret[cat] = LogPair(dex, []);
    }

    return ret;
  }

  private static pure ulong[] initOrder(ulong l) in (l > 0) {
    ulong[] ret = [0];
    while (ret.length < l) {
      ret ~= 0;
    }

    return ret;
  }

  private pure this(dg.LogCategory!(ID)[ID_CNT] lcs) {
    this.logs = initLogs();
    this.cats = lcs;
    this.orderTracker = initOrder(lcs.length);
  }

  static dtmo.Option!(Logger) make(dg.LogCategory!(ID)[ID_CNT] cats) {
    alias Ret = typeof(return);
    if (dg.LogCategory!(ID).nameOverlap(cats)) {
      return Ret.make();
    }

    return Ret.make(new Logger(cats));
  }

  //pure bool isCategory() {
  //  foreach(cur; this.cats) {
  //    if (cur.id == cat) {
  //      return true;
  //    }
  //  }
  //  return false;
  //}

  pure private ulong getCatDex(ID cat) out(d; d < ID_CNT) {

    pure bool delegate(dg.LogCategory!(ID)) targeting = (dg.LogCategory!(ID) c) {
      return c.id == cat;
    };

    alias CFG = das.SearchConfig!(dg.LogCategory!(ID)).ChangeMode!(das.SearchMode.Once).ChangeTargeting!(das.SearchTargeting.Delegate);
    auto once = das.arraySearch!(CFG)(this.cats, targeting);
    assert(once.isSome());
    return once.get();
  }

  pure void incOrder(ID cat) {
    immutable(ulong) index = getCatDex(cat);
    this.orderTracker[index] += 1;
  }

  private alias Conf = dt.Confirmation;

  pure Conf logln(Stamp tag)(ID cat, string msg) if (tag != dg.Stamp.Time) {
    immutable(ulong) index = getCatDex(cat);
    if (this.cats[index].stamp != tag) {
      return Conf.Failure;
    }


    static if (tag == Stamp.Order) {
      this.logs[cat].logs ~= Log(msg, this.orderTracker[index], this.orderSum());
    } else {
      this.logs[cat].logs ~= Log(msg);
    }

    incOrder(cat);
    return Conf.Success;
  }

  Conf logln(Stamp tag)(ID cat, string msg) if (tag == dg.Stamp.Time) {
    immutable(ulong) index = getCatDex(cat);
    if (this.cats[index].stamp != tag) {
      return Conf.Failure;
    }

    this.logs[cat].logs ~= Log(msg, dg.UnixStamp.make());
    return Conf.Success;
  }

  private void flushln(ulong cat, string log) in (cat < this.cats.length) {
    this.cats[cat].dst.writeln(this.idStr(this.getCat(cat)) ~ ": " ~ log);
  }

  Conf logln(ID cat, string msg) {
    final switch(this.cats[getCatDex(cat)].stamp) {
      static foreach(ss; ["Order", "Time", "None"]) {
        mixin("case Stamp.", ss, ": return logln!(Stamp.", ss,")(cat, msg);");
      }
    }
  }

  private const pure ID getCat(ulong cat) in (cat < this.cats.length) {
    return this.cats[cat].id;
  }

  private ulong _flushcat(ulong cat) in (cat < this.cats.length) {
    const ID catid = this.getCat(cat);
    const auto curcat = this.logs[catid].logs;
    ulong ret = curcat.length;
    foreach(log; curcat) {
      this.flushln(cat, log.format(this.idStr(catid)));
    }

    this.logs[catid].logs = [];
    return ret;
  }

  ulong flush() {
    ulong ret = 0;
    foreach(i, cat; this.cats) {
      ret += this._flushcat(i);
    }
    return ret;
  }

  ulong flushcat(ID cat) {
    return this._flushcat(getCatDex(cat));
  }

  version(unittest) {
    pure string[] reviewCat(ID cat) {
      string[] ret;

      foreach(log; this.logs[cat].logs) {
        ret ~= log.format(this.idStr(cat));
      }

      return ret;
    }
  }
}

unittest {
  import ss = std.string;
  alias LD = dg.LogDestination;

  enum TestCats {
    None, Order, Other
  }

  alias LCat = dg.LogCategory!(TestCats);
  alias TLog = Logger!(TestCats);
  LCat[] testCats = [];
  foreach (name; st.EnumMembers!(TestCats)) {
    Stamp s = Stamp.Order;
    if (name == TestCats.None) {
      s = Stamp.None;
    }
    testCats ~= dg.LogCategory!(TestCats)(name, LD.makeNone(), Stamp.Order);
  }

  assert(TLog.ID_CNT == testCats.length);


  TLog tl = TLog.make(testCats[0..Logger!(TestCats).ID_CNT]).get();
  //assert(Logger!(string).make([LCat("overlap", LD.makeNone(), Stamp.Order),
  //                    LCat("overlap", LD.makeNone(), Stamp.Time)]).isNone());

  enum O1 = TestCats.Order;
  enum O2 = TestCats.Other; /*
  assert(tl.logln("info", "info log msg"));

  auto f1 = tl.flushcat("info");
  assert(f1.isSome());
  assert(f1.get() == 1);

  assert(tl.logln("info", "log msg 2"));
  assert(tl.logln!(Stamp.Order)("info", "log 3"));

  string[] forReview = tl.reviewCat("info");
  assert(forReview[0] == "info (1 1): log msg 2");
  assert(forReview[1] == "info (2 2): log 3");

  auto f2 = tl.flushcat("debug");
  assert(f2.isSome());
  assert(f2.get() == 0);

  assert(tl.logln("err", "crashing"));
  assert(tl.reviewCat("err")[0] == "err (3 0): crashing");

  tl.logln("info", "another log");
  forReview = tl.reviewCat("info");
  assert(forReview[0] == "info (1 1): log msg 2");
  assert(forReview[1] == "info (2 2): log 3");
  assert(forReview[2] == "info (4 3): another log");

  ulong flushed = tl.flush();
  assert(flushed == 4, ss.format("%d", flushed));
 */
}
