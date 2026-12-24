module dulib.logging.simple;

import dl = dulib.logging;
import dt = dulib.types;

struct Logger {
  string[] logs;

  pure void logln(string msg) {
    this.logs ~= msg;
  }

  void flush(dl.LogDestination dst) {
    dst.writeln(this.logs);
    this.logs = [];
  }

}

unittest {
  Logger l = Logger();

  l.logln("abc");
  assert(l.logs.length == 1);
  assert(l.logs[0] == "abc");

}
