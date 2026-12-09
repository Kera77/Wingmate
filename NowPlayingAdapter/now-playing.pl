#!/usr/bin/perl
# Loads Wingmate's Now Playing adapter into perl and runs it (spec MU-11). perl is a platform
# binary, so MediaRemote answers it on macOS 15.4 and later.
use strict;
use warnings;
use DynaLoader;

$| = 1;
my ($library, $mode) = @ARGV;
my %entries = (stream => "wingmate_now_playing_stream", send => "wingmate_now_playing_send");
die "now-playing: usage: now-playing.pl <library> stream|send\n" unless defined $library && -f $library && defined $mode && exists $entries{$mode};
my $handle = DynaLoader::dl_load_file($library, 0) or die "now-playing: " . DynaLoader::dl_error() . "\n";
my $symbol = DynaLoader::dl_find_symbol($handle, $entries{$mode}) or die "now-playing: " . DynaLoader::dl_error() . "\n";
DynaLoader::dl_install_xsub("main::wingmate_run", $symbol);
wingmate_run();
