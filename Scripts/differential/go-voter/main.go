// Voter for the Go peer. Reads cases on stdin, writes results on stdout.
// run.sh copies this file into the peer checkout (module sequencehash-go,
// fetched at its pinned commit) and builds it there with GOPROXY=off.
// At that pin mac.New's only error is a too-short key, so any mac.New error
// maps to "reject"; hash.New never errors. One instance per case: the peer
// panics on a second Result.
package main

import (
	"bufio"
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"fmt"
	"io"
	"os"

	shhash "sequencehash-go/hash"
	shmac "sequencehash-go/mac"
)

type caseInput struct {
	ID         *int     `json:"id"`
	Function   string   `json:"function"`
	Key        string   `json:"key"`
	Customizer string   `json:"customizer"`
	Items      []string `json:"items"`
}

type caseOutput struct {
	ID     int    `json:"id"`
	Output string `json:"output,omitempty"`
	Reject string `json:"reject,omitempty"`
}

func evalCase(c caseInput) (caseOutput, error) {
	if c.ID == nil {
		return caseOutput{}, fmt.Errorf("missing case id")
	}
	key, err := hex.DecodeString(c.Key)
	if err != nil {
		return caseOutput{}, fmt.Errorf("case %d: bad key hex: %w", *c.ID, err)
	}
	cust, err := hex.DecodeString(c.Customizer)
	if err != nil {
		return caseOutput{}, fmt.Errorf("case %d: bad customizer hex: %w", *c.ID, err)
	}
	items := make([][]byte, len(c.Items))
	for i, itemHex := range c.Items {
		items[i], err = hex.DecodeString(itemHex)
		if err != nil {
			return caseOutput{}, fmt.Errorf("case %d: bad item %d hex: %w", *c.ID, i, err)
		}
	}

	var digest []byte
	switch c.Function {
	case "hash":
		if len(key) != 0 {
			return caseOutput{}, fmt.Errorf("case %d: hash case has non-empty key", *c.ID)
		}
		h, err := shhash.New(sha256.New)
		if err != nil {
			return caseOutput{}, fmt.Errorf("case %d: hash.New: %w", *c.ID, err)
		}
		for _, item := range items {
			h.Add(item)
		}
		digest = h.ResultWithCustomizer(cust)
	case "mac":
		m, err := shmac.New(sha256.New, key)
		if err != nil {
			return caseOutput{ID: *c.ID, Reject: "key-too-short"}, nil
		}
		for _, item := range items {
			m.Add(item)
		}
		digest = m.ResultWithCustomizer(cust)
	default:
		return caseOutput{}, fmt.Errorf("case %d: unknown function %q", *c.ID, c.Function)
	}
	return caseOutput{ID: *c.ID, Output: hex.EncodeToString(digest)}, nil
}

func main() {
	dec := json.NewDecoder(bufio.NewReaderSize(os.Stdin, 256*1024))
	out := bufio.NewWriterSize(os.Stdout, 64*1024)
	enc := json.NewEncoder(out)
	enc.SetEscapeHTML(false)

	for {
		var c caseInput
		err := dec.Decode(&c)
		if err == io.EOF {
			break
		}
		if err != nil {
			fmt.Fprintf(os.Stderr, "go-voter: decode error: %v\n", err)
			os.Exit(1)
		}
		res, err := evalCase(c)
		if err != nil {
			fmt.Fprintf(os.Stderr, "go-voter: %v\n", err)
			os.Exit(1)
		}
		if err := enc.Encode(res); err != nil {
			fmt.Fprintf(os.Stderr, "go-voter: encode error: %v\n", err)
			os.Exit(1)
		}
	}
	if err := out.Flush(); err != nil {
		fmt.Fprintf(os.Stderr, "go-voter: flush error: %v\n", err)
		os.Exit(1)
	}
}
