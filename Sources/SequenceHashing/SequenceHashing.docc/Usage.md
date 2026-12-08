# Usage

How to feed a sequence to ``SequenceHash`` and ``SequenceMAC`` so that distinct inputs stay distinct.

## Overview

``SequenceHash`` and ``SequenceMAC`` hash a sequence of byte strings, and item boundaries are part of the input. Their documentation shows basic use; this article is about building the sequence so that two different inputs never produce the same one.

## Give each use its own customization

A customization string separates one use of the hash from another. Use one distinct string per use, such as `"com.example.receipt.v1"`. The API has no default. An empty customization is accepted and is what the spec uses when none is given ("Customization strings": "Customization strings are optional: if not specified by a user, the empty string is used."), so pass an empty one only deliberately.

## One call is one item

One ``SequenceHash/appendItem(_:)`` call is one item. Calls do not concatenate: appending `a` and then `b` is the sequence `[a, b]`, not `[a + b]`. These four inputs all produce different digests: `["ab"]`, `["a", "b"]`, `[]` and `[""]`.

Empty items count. The spec ("`Encode`") states: "Note that empty bytestrings are NOT ignored." An empty sequence is also valid: the spec ("SequenceFunction") states that "SequenceFunction, and the specific instantiations of SequenceHash and SequenceMAC (described below), can be computed over an empty set of inputs."

## Optional fields

An empty item cannot tell an absent field from a field that is present and empty. Give every optional field a fixed position and an explicit presence marker, and append the same number of items whether or not the field is present:

```swift
hash.appendItem(Data(name.utf8))
hash.appendItem([nickname == nil ? 0 : 1] as [UInt8])  // presence marker
hash.appendItem(Data((nickname ?? "").utf8))  // empty when absent
```

## Authenticate with SequenceMAC

To authenticate data with a key, use ``SequenceMAC``, which requires a key of at least 32 bytes. Do not pass a key as a ``SequenceHash`` item or as its customization: ``SequenceHash`` has no key input, so a key passed that way skips the key-length check and the keyed construction, and the result is not a ``SequenceMAC``.

To verify a received code, rebuild the ``SequenceMAC`` over the received items and call ``SequenceMAC/isValidAuthenticationCode(_:)``. Do not compare codes with `==` on your own bytes: it is not guaranteed to be constant time. The method also requires exactly the hash's output length, so a truncated code never verifies.

## No streaming within an item

``SequenceHash/appendItem(_:)`` takes a whole item. There is no way to add an item in pieces, so appending a value in chunks would make each chunk its own item: append the complete value. See <doc:Conformance> for what is and is not supported.
