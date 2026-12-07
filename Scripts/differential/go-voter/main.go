// Voter for the Go peer. Reads cases on stdin, writes results on stdout.
// run.sh copies this file into the peer checkout (module sequencehash-go,
// fetched at its pinned commit) and builds it there with GOPROXY=off.
// At that pin mac.New's only error is a too-short key, so any mac.New error
// maps to "reject"; hash.New never errors. One instance per case: the peer
// panics on a second Result.
package main

import (
	_ "sequencehash-go/hash"
	_ "sequencehash-go/mac"
)

func main() {
	panic("not implemented")
}
