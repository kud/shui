#!/usr/bin/perl
# The optional helper behind `shui quote run` (src/components/quote.zsh). Core
# Perl only. Three modes:
#
#   fg
#       exit 0 when this process may drive the terminal: /dev/tty opens and our
#       process group is the one in its foreground.
#   child <cols> <rows> <stdin-fd|-> -- <command> [args…]
#       runs inside the pseudo-terminal: sizes it, runs the command, and reports
#       a Ctrl-C with a private sequence, because the caller's shell is outside
#       that terminal and never receives the signal.
#   filter <width> <gutter> <bare-gutter> <eol>
#       copies stdin to stdout with the gutter in front of every row. It keeps
#       just enough of a terminal's state (column, colour) to survive colours,
#       carriage returns, cursor movement and lines longer than <width>. Exits
#       3 when `child` reported a Ctrl-C.
use strict;
use warnings;
use POSIX qw(:sys_wait_h);

my $mode = shift // '';
my $interrupt = "\e]777;shui-quote;interrupt\a";

if ($mode eq 'fg') {
  open my $tty, '+<', '/dev/tty' or exit 1;
  exit(POSIX::tcgetpgrp(fileno $tty) == getpgrp() ? 0 : 1);
}

if ($mode eq 'child') {
  my ($cols, $rows, $fd) = splice @ARGV, 0, 3;
  shift @ARGV if @ARGV && $ARGV[0] eq '--';
  system("stty cols $cols rows $rows 2>/dev/null");
  @ENV{qw(COLUMNS LINES)} = ($cols, $rows);
  # The caller's own stdin, when it was not the terminal (</dev/null, a pipe).
  if ($fd ne '-') {
    open STDIN, '<&', int $fd or die "shui quote: stdin: $!\n";
    POSIX::close($fd);
  }
  my $interrupted = 0;
  $SIG{INT} = sub { $interrupted = 1 };
  $SIG{QUIT} = 'IGNORE';
  my $pid = fork() // die "shui quote: fork: $!\n";
  if (!$pid) {
    $SIG{INT} = $SIG{QUIT} = 'DEFAULT';
    { exec { $ARGV[0] } @ARGV }
    print STDERR "shui quote: $ARGV[0]: $!\n";
    POSIX::_exit(127);
  }
  1 while waitpid($pid, 0) != $pid;
  my $status = $?;
  if ($interrupted) {
    syswrite STDOUT, $interrupt;
    exit 130;
  }
  exit($status & 127 ? 128 + ($status & 127) : $status >> 8);
}

die "usage: quote.pl fg|child|filter\n" unless $mode eq 'filter';

my ($width, $gutter, $bare, $eol) = @ARGV;
$width ||= 1 << 30;
$SIG{INT} = 'IGNORE';    # Ctrl-C is the command's: drain what it still says.
binmode STDIN;
binmode STDOUT;
$| = 1;

my $out    = '';
my $col    = 0;     # column inside the quote, 0 is just after the gutter
my $margin = 1;     # the real cursor is at column 0: a gutter is owed
my $dirty  = 0;     # this row holds text
my $below  = 0;     # rows the command moved the cursor up and not back down
my ($nowrap, $hidden, $alternate, $interrupted) = (0, 0, 0, 0);
my %sgr;
my @saved = (0, 1);

sub colour {
  my @on = grep { defined } @sgr{qw(bold dim italic underline blink inverse hidden strike fg bg)};
  return @on ? "\e[" . join(';', @on) . 'm' : '';
}

sub set_colour {
  my @p = split /;/, $_[0], -1;
  @p = (0) unless @p;
  my %on = (1 => 'bold', 2 => 'dim', 3 => 'italic', 4 => 'underline', 5 => 'blink', 7 => 'inverse', 8 => 'hidden', 9 => 'strike');
  my %off = (22 => [qw(bold dim)], 23 => ['italic'], 24 => ['underline'], 25 => ['blink'], 27 => ['inverse'], 28 => ['hidden'], 29 => ['strike']);
  while (@p) {
    my $p = shift @p;
    $p = 0 if $p eq '';
    if ($p =~ /^(\d+):/) {
      $sgr{ $1 == 4 ? 'underline' : $1 == 48 ? 'bg' : 'fg' } = $p;
    } elsif ($p !~ /^\d+$/) {
      next;
    } elsif ($p == 0) {
      %sgr = ();
    } elsif (($p == 38 || $p == 48) && @p) {
      my @rest = splice @p, 0, ($p[0] eq '2' ? 4 : 2);
      $sgr{ $p == 38 ? 'fg' : 'bg' } = join ';', $p, @rest;
    } elsif ($on{$p}) {
      $sgr{ $on{$p} } = $p;
    } elsif ($off{$p}) {
      delete @sgr{ @{ $off{$p} } };
    } elsif (($p >= 30 && $p <= 37) || ($p >= 90 && $p <= 97)) {
      $sgr{fg} = $p;
    } elsif (($p >= 40 && $p <= 47) || ($p >= 100 && $p <= 107)) {
      $sgr{bg} = $p;
    } elsif ($p == 39) {
      delete $sgr{fg};
    } elsif ($p == 49) {
      delete $sgr{bg};
    }
  }
}

sub draw_gutter {
  my $c = colour();
  $out .= ($c ? "\e[0m" : '') . $gutter . $c;
  $margin = 0;
}

sub newline {
  # A row nothing was written on still belongs to the quote.
  if ($margin && !$dirty) {
    my $c = colour();
    $out .= ($c ? "\e[0m" : '') . $bare . $c;
  }
  $out .= $eol;
  ($col, $margin, $dirty) = (0, 1, 0);
  $below-- if $below;
}

# Room for $n cells on this row, wrapping inside the quote when there is none.
sub room {
  my ($n) = @_;
  if ($col + $n > $width) {
    return 0 if $nowrap;
    my $c = colour();
    $out .= ($c ? "\e[0m" : '') . $eol . $c;
    ($col, $margin) = (0, 1);
    $below-- if $below;
  }
  draw_gutter() if $margin;
  $dirty = 1;
  return 1;
}

sub text {
  my ($s) = @_;
  while (length $s) {
    return unless room(1);
    my $take = $width - $col;
    $take = length $s if $take > length $s;
    $out .= substr $s, 0, $take, '';
    $col += $take;
  }
}

sub wide_char {
  my ($bytes) = @_;
  my $char = $bytes;
  utf8::decode($char);
  my $n = $char =~ /^[\p{Mn}\p{Me}\x{200b}-\x{200f}\x{fe00}-\x{fe0f}]/ ? 0
    : $char =~ /^[\p{East_Asian_Width=Wide}\p{East_Asian_Width=Fullwidth}]/ ? 2
    : 1;
  return unless $n == 0 || room($n);
  $out .= $bytes;
  $col += $n;
}

sub carriage_return {
  $out .= "\r";
  ($col, $margin) = (0, 1);
}

# The gutter again after an erase took it, leaving the cursor where it was.
sub redraw_gutter {
  my $at = $col;
  $out .= "\r";
  draw_gutter();
  $out .= "\e[" . ($at + 5) . 'G' if $at;
}

sub csi {
  my ($seq, $params, $inter, $final) = @_;
  if ($params =~ /^[?<=>]/ || length $inter) {
    if ($params =~ /^\?(.*)$/ && ($final eq 'h' || $final eq 'l')) {
      my $set = $final eq 'h';
      for my $m (split /;/, $1) {
        $hidden    = !$set if $m eq '25';
        $nowrap    = !$set if $m eq '7';
        $alternate = $set  if $m =~ /^(47|1047|1049)$/;
      }
    }
    $out .= $seq;
    return;
  }
  my ($first) = $params =~ /^(\d*)/;
  my $n = $first || 1;
  if ($final eq 'm') {
    set_colour($params);
    $out .= $seq unless $margin;
  } elsif ($final eq 'A' || $final eq 'F') {
    $below += $n;
    $out .= "\e[${n}A";
    carriage_return() if $final eq 'F';
    $dirty = 1;
  } elsif ($final eq 'B' || $final eq 'E') {
    $below = $below > $n ? $below - $n : 0;
    $out .= "\e[${n}B";
    carriage_return() if $final eq 'E';
  } elsif ($final eq 'C') {
    draw_gutter() if $margin;
    $col = $col + $n > $width - 1 ? $width - 1 : $col + $n;
    $out .= $seq;
  } elsif ($final eq 'D') {
    if ($n >= $col) {
      carriage_return();
    } else {
      $col -= $n;
      $out .= $seq;
    }
  } elsif ($final eq 'G' || $final eq '`') {
    if ($n <= 1) {
      carriage_return();
    } else {
      draw_gutter() if $margin;
      $col = $n - 1;
      $out .= "\e[" . ($n + 4) . 'G';
    }
  } elsif ($final eq 'H' || $final eq 'f') {
    my ($row, $c) = $params =~ /^(\d*);?(\d*)/;
    $row ||= 1;
    $c ||= 1;
    $col    = $c - 1;
    $margin = $col == 0;
    $out .= "\e[$row;" . ($margin ? 1 : $c + 4) . 'H';
  } elsif ($final eq 'K') {
    my $what = $first || 0;
    if ($what == 0) {
      draw_gutter() if $margin;
      $out .= $seq;
      $dirty = 0 if $col == 0;
    } else {
      $out .= $seq;
      redraw_gutter();
      $dirty = 0 if $what == 2;
    }
  } elsif ($final eq 'J') {
    if (($first || 0) == 0) {
      draw_gutter() if $margin;
      $out .= $seq;
    } else {
      $out .= $seq;
      redraw_gutter();
    }
  } elsif ($final eq 's') {
    @saved = ($col, $margin);
    $out .= $seq;
  } elsif ($final eq 'u') {
    ($col, $margin) = @saved;
    $out .= $seq;
  } else {
    $out .= $seq;
  }
}

my $buf = '';

# Consumes $buf as far as it is whole; an escape sequence or a character cut by
# the read boundary waits for the next one.
sub consume {
  while (length $buf) {
    if ($alternate) {    # a full-screen program: its screen, untouched
      if ($buf =~ s/\A(.*?)(\e\[\?(?:47|1047|1049)l)//s) {
        $out .= "$1$2";
        $alternate = 0;
        next;
      }
      my $keep = $buf =~ /(\e[^\e]{0,7})\z/ ? length $1 : 0;
      $out .= substr $buf, 0, length($buf) - $keep, '';
      last;
    }
    if    ($buf =~ s/\A([\x20-\x7e]+)//) { text($1) }
    elsif ($buf =~ s/\A\r*\n//)          { newline() }
    elsif ($buf =~ /\A\r+\z/)            { last }
    elsif ($buf =~ s/\A\r+//)            { carriage_return() }
    elsif ($buf =~ s/\A(\e\[([0-?]*)([ -\/]*)([@-~]))//) { csi($1, $2, $3, $4) }
    elsif ($buf =~ s/\A(\e[\]P^_].*?(?:\a|\e\\))//s) {
      my $string = $1;
      if ($string eq $interrupt) { $interrupted = 1 }
      else {
        # A link opening at the margin must not take the gutter into it.
        draw_gutter() if $margin && $string =~ /\A\e\]8;[^;]*;[^\a\e]/;
        $out .= $string;
      }
    }
    elsif ($buf =~ s/\A(\e[()*+#%].)//s)                 { $out .= $1 }
    elsif ($buf =~ s/\A\e7//) { @saved = ($col, $margin); $out .= "\e7" }
    elsif ($buf =~ s/\A\e8//) { ($col, $margin) = @saved; $out .= "\e8" }
    elsif ($buf =~ /\A\e(?:\[[0-?]*[ -\/]*|[\]P^_].{0,4096}|[()*+#%])?\z/s) { last }
    elsif ($buf =~ s/\A(\e[^\[\]P^_])//s) { $out .= $1 }
    elsif ($buf =~ s/\A\t//) {
      my $n = 8 - $col % 8;
      $n = $width - $col if $col + $n > $width;
      text(' ' x $n) if $n > 0;
    }
    elsif ($buf =~ s/\A\x08//) {
      if ($col > 0) { $col--; $out .= "\x08" }
    }
    elsif ($buf =~ s/\A([\xc2-\xdf][\x80-\xbf]|[\xe0-\xef][\x80-\xbf]{2}|[\xf0-\xf4][\x80-\xbf]{3})//) {
      wide_char($1);
    }
    elsif ($buf =~ /\A[\xc2-\xf4][\x80-\xbf]{0,2}\z/) { last }
    elsif ($buf =~ s/\A([\x80-\xff])//)              { text($1) }
    else { $out .= substr $buf, 0, 1, '' }    # other control bytes, as they are
  }
}

while (1) {
  my $read = sysread STDIN, my $chunk, 65536;
  next if !defined $read && $!{EINTR};
  last unless $read;
  $buf .= $chunk;
  consume();
  print $out;
  $out = '';
}

# The command is over: whatever follows must start on a clean row of its own.
$buf =~ s/\r+\z//;
$out .= $buf;
$out .= "\e[${below}B" if $below;
if ($dirty) {
  $out .= $eol;
} elsif (!$margin) {
  $out .= "\r\e[K";
}
$out .= "\e[0m" if colour();
$out .= "\e[?25h" if $hidden;
$out .= "\e[?7h" if $nowrap;
$out .= "\e[?1049l" if $alternate;
print $out;
exit($interrupted ? 3 : 0);
