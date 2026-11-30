#!/usr/bin/perl
# dh's runit addon, empty (cuts.txt `env PERL5LIB=@CROSS@/perl:...`): for a
# source whose rules say `dh $@ --with=runit` when dh-runit is not in the
# chroot. It adds no dh_runit step, so no runit service files are installed.
use strict;
use warnings;
1;
