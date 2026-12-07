module dulib.logging.sync;

import sio = std.stdio;
import sf = std.file;
import sds = std.datetime.systime;
import ss = std.string;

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

class Logger {
  alias LogPair = dtp.Duo!(ulong, Log[], "cfg", "logs", dt.Mut);
  alias Logs = LogPair[string];
  Logs logs;
  dg.LogCategory[] cats;
  ulong[] orderTracker;

  pure ulong orderSum() {
    ulong ret = this.orderTracker[0];
    for(ulong dex = 1; dex < cats.length; dex++) {
      ret += this.orderTracker[dex];
    }

    return ret;
  }

  invariant {
    assert(this.cats.length == this.orderTracker.length);

    foreach(i, cat; this.cats) {
      foreach(log; this.logs[cat.name].logs) {
        assert(log.checkStampType(this.cats[i].stamp));
      }

      assert(this.logs[cat.name].cfg == i); // should remain synced
    }
  }

  private static pure Logs initLogs(dg.LogCategory[] cats) {
    Logs ret;
    foreach (dex, cat; cats) {
      ret[cat.name] = LogPair(dex, []);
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

  private pure this(dg.LogCategory[] lcs) {
    this.logs = initLogs(lcs);
    this.cats = lcs;
    this.orderTracker = initOrder(lcs.length);
  }

  static dtmo.Option!(Logger) make(dg.LogCategory[] cats) {
    alias Ret = typeof(return);
    if (dg.LogCategory.nameOverlap(cats)) {
      return Ret.make();
    }

    return Ret.make(new Logger(cats));
  }

  pure bool isCategory(string cat) {
    foreach(cur; this.cats) {
      if (cur.name == cat) {
        return true;
      }
    }
    return false;
  }

  pure private ulong getCatDex(string cat) out(d; d < this.cats.length) {
    assert(isCategory(cat));

    pure bool delegate(dg.LogCategory) targeting = (dg.LogCategory c) {
      return c.name == cat;
    };

    alias CFG = das.SearchConfig!(dg.LogCategory).ChangeMode!(das.SearchMode.Once).ChangeTargeting!(das.SearchTargeting.Delegate);
    auto once = das.arraySearch!(CFG)(this.cats, targeting);
    assert(once.isSome());
    return once.get();
  }

  pure void incOrder(string cat) {
    assert(isCategory(cat));
    immutable(ulong) index = getCatDex(cat);
    this.orderTracker[index] += 1;
  }

  private alias Conf = dt.Confirmation;

  pure Conf logln(Stamp tag)(string cat, string msg) if (tag != dg.Stamp.Time) {
    if (!isCategory(cat)) {
      return Conf.Failure;
    }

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

  Conf logln(Stamp tag)(string cat, string msg) if (tag == dg.Stamp.Time) {
    if (!isCategory(cat)) {
      return Conf.Failure;
    }

    immutable(ulong) index = getCatDex(cat);
    if (this.cats[index].stamp != tag) {
      return Conf.Failure;
    }

    this.logs[cat].logs ~= Log(msg, dg.UnixStamp.make());
    return Conf.Success;
  }

  private void flushln(ulong cat, string log) in (cat < this.cats.length) {
    this.cats[cat].dst.writeln(this.getCat(cat) ~ ": " ~ log);
  }

  Conf logln(string cat, string msg) {
    final switch(this.cats[getCatDex(cat)].stamp) {
      static foreach(ss; ["Order", "Time", "None"]) {
        mixin("case Stamp.", ss, ": return logln!(Stamp.", ss,")(cat, msg);");
      }
    }
  }

  private const pure string getCat(ulong cat) in (cat < this.cats.length) {
    return this.cats[cat].name;
  }

  private ulong _flushcat(ulong cat) in (cat < this.cats.length) {
    const string catname = this.getCat(cat);
    const auto curcat = this.logs[catname].logs;
    ulong ret = curcat.length;
    foreach(log; curcat) {
      this.flushln(cat, log.format(catname));
    }

    this.logs[catname].logs = [];
    return ret;
  }

  ulong flush() {
    ulong ret = 0;
    foreach(i, cat; this.cats) {
      ret += this._flushcat(i);
    }
    return ret;
  }

  dtmo.Option!(ulong) flushcat(string cat) {
    if (!isCategory(cat)) {
      return dtmo.Option!(ulong).make();
    }

    immutable(ulong) index = getCatDex(cat);
    return dtmo.Option!(ulong).make(this._flushcat(index));
  }

  version(unittest) {
    pure string[] reviewCat(string cat) {
      assert(isCategory(cat));
      string[] ret;

      foreach(log; this.logs[cat].logs) {
        ret ~= log.format(cat);
      }

      return ret;
    }
  }
}

unittest {
  import ss = std.string;
  alias LD = dg.LogDestination;

  enum string[] testCNames = ["info", "debug", "err"];
  dg.LogCategory[] testCats = [];
  foreach (name; testCNames) {
    testCats ~= dg.LogCategory(name, LD.makeNone(), Stamp.Order);
  }

  assert(testCNames.length == testCats.length);



  Logger tl = Logger.make(testCats).get();
  assert(Logger.make([dg.LogCategory("overlap", LD.makeNone(), Stamp.Order),
                      dg.LogCategory("overlap", LD.makeNone(), Stamp.Time)]).isNone());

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
}
