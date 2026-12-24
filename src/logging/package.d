module dulib.logging;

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

void errPrint(string txt) {
  sio.stderr.write(txt);
}

void errPrintln(string txt) {
  sio.stderr.writeln(txt);
}

private alias LO = LogOut;
enum LogOutput : LO {
  StdOut = LO.StdOut, StdErr = LO.StdErr, None = LO.None
}

private enum LogOut {
  File, StdOut, StdErr, None
}

enum WriteMode : immutable(char[2]) {
  Overrite = ['w', '='], Append = ['a', '='], Write = ['w', '+'], Create = ['c', '+']
}

private struct FlushTimer {
  /*
    Using with Logger would force Logger to be constantly impure . . . Using
    this as originally intended likely would require a lot of comptime/meta
    programming which I am obviously capable of (see arraySearch), ultimately
    integration is a project for a later date, especially if I want both
    timers either master xor per category

    Integration is going to have to wait as I want some sort of time stamping
    capability, either time or order first

    Not to mention the question of making this multi threaded safe . . . which
    may mean a rework . . . time will tell

    TODO (11-16-26): integration
  */
  immutable(ulong) max;
  ulong current = 0;

  this(ulong mx) {
    this.max = mx;
    this.current = mx;
  }

  bool tick() in (this.current > 0) out (r; this.current > 0) {
      this.current -= 1; //tick

    if (this.current > 0) {
      return false;
    }

    assert(this.current == 0);

    //reset
    this.current = this.max;
    return true;
  }
}

struct LogDestination {
  alias Self = LogDestination;
  immutable(LO) tag;
  private alias FileCfg = dtp.Duo!(dtf.Path, WriteMode, "path", "mode");
  alias LFile = immutable(dtmo.Option!(FileCfg));
  LFile logFile;

  pure invariant {
    bool ft = this.tag == LO.File; // file tag
    bool some = this.logFile.isSome();
    assert(dl.imply(ft, some) && dl.imply(!ft, !some));
  }

  pure private this(LogOutput lo) {
    this.tag = lo;
    this.logFile = LFile.make();
  }

  pure private this(LFile lf) {
    this.logFile = lf;
    this.tag = LO.File;
  }

  pure static Self makeOut() {
    return Self(LogOutput.StdOut);
  }

  pure static Self makeErr() {
    return Self(LogOutput.StdErr);
  }

  pure static Self makeNone() {
    return Self(LogOutput.None);
  }

  static dtmo.Option!(Self) makeFile(dtf.Path file, WriteMode mode) {
    alias Ret = typeof(return);
    immutable(string) path = file.getText();

    if (mode[1] == '=' && !sf.exists(path)) {
      return Ret.make();
    }

    return Ret.make(Self(LFile.make(FileCfg(file, mode))));
  }

  static dtmo.Option!(Self) makeFile(string file, WriteMode mode) {
    alias Ret = typeof(return);
    auto path = dtf.Path.make(file);

    if (path.isNone()) {
      return Ret.make();
    }

    return LogDestination.makeFile(path.get(), mode);
  }

  const void writeln(string[] ss) {
    final switch (this.tag) {
      case LO.StdOut: {
        foreach (s; ss) {
          sio.writeln(s);
        }
      } break;
      case LO.StdErr: {
        foreach (s; ss) {
          sio.stderr.writeln(s);
        }
      } break;
      case LO.File: {
        // This is better for writing many lines, but no quite what I wanted as
        // This only works if I have an array of ready to write strings . . .
        //
        // Though Does give me an idea for a more Functional version
        // Reminder: T[], T -> string
        assert(this.logFile.isSome());
        string path = this.logFile.get().path.getText();
        auto opened = sio.File(path);
        foreach (s; ss) {
          opened.writeln(s);
        }
        opened.close();
      } break;
      case LO.None: {} break;
    }
  }

  const void writeln(string s) {
    final switch (this.tag) {
      case LO.StdOut: {
        sio.writeln(s);
      } break;
      case LO.StdErr: {
        sio.stderr.writeln(s);
      } break;
      case LO.None: {} break;
      case LO.File: {
        // This is terrible for writing a bunch of lines
        // TODO: better multi line writing/peristent handle
        assert(this.logFile.isSome());
        string path = this.logFile.get().path.getText();
        auto opened = sio.File(path);
        opened.writeln(s);
        opened.close();
      }
    }
  }
}

enum Stamp {
  Time, Order, None
}

struct UnixStamp {
  alias TStamp = long;
  immutable(TStamp) time;

  static TStamp getTime() {
    return sds.Clock.currTime().toUnixTime!(TStamp);
  }

  pure private this(TStamp t) {
    this.time = t;
  }

  static public UnixStamp make() {
    return UnixStamp(UnixStamp.getTime());
  }

}

struct LogCategory {
  immutable(string) name;
  immutable(LogDestination) dst;
  immutable(Stamp) stamp;

  this(string n, LogDestination d, Stamp s) {
    this.name = n;
    this.dst = d;
    this.stamp = s;
  }

  static bool nameOverlap(LogCategory[] ary) {
    if (ary.length <= 1) {
      return false;
    }

    foreach(dex, cat; ary) {
      string name = ary[dex].name;

      foreach(c; ary[(dex+1)..$]) {
        if (c.name == name) {
          return true;
        }
      }
    }

    return false;
  }
}
