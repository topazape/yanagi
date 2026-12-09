# Yanagi Swift IPC check

The SwiftPM package contains the Swift Mach client (`YanagiMozcIPC`), generated protobuf module (`YanagiMozcProto`), and a command-line conversion check (`yanagi-poc`). It connects to the same external Mach service as the IME.

## Verify a Homebrew server on Apple Silicon macOS

With Swift 6.2 or newer installed via Xcode Command Line Tools, set up the service as described in the [mozc-server-macos README](https://github.com/topazape/mozc-server-macos#readme). Run from the Yanagi repository root:

```sh
brew services info mozc-server-macos
cat "$(brew --prefix mozc-server-macos)/upstream-sha.txt"
brew install protobuf swift-protobuf
./scripts/fetch-mozc-proto.sh
swift run --package-path poc yanagi-poc kanji 漢字
```

The optional final argument checks for an exact candidate and gives a nonzero exit status if it is absent. To verify existing user dictionary data, repeat with the romaji reading and exact spelling of a distinctive entry already registered in the test user's OSS Mozc profile. Use a word that will not normally be in the system dictionary, with Mozc incognito mode off. If checking immediately after a cold start, repeat once the server has loaded its user dictionary in the background. The CLI deletes its conversion session without committing the candidate or editing the dictionary. Repeat the same conversion in Yanagi to verify the candidate window presents it.

```sh
swift run --package-path poc yanagi-poc '<romaji reading>' '<existing dictionary word>'
```

The M0 protobuf pin matches Homebrew Mozc `3.35.6354`, upstream commit `2b9916deb8204f121a91e6ddad7bf88f0567d706`. The server version and SHA should be recorded when repeating verification after a Homebrew upgrade. The server repository has its own C++ smoke check for launchd and upstream IPC.

## Mach message buffer

`mach_msg()` takes a `UnsafeMutablePointer<mach_msg_header_t>` — from
Swift's point of view, a pointer to just the `header` field of our
`{header, body, data, count}` message struct. But the *kernel* writes the
received OOL descriptor straight into the memory following that pointer
(`.body`, `.data`, `.count` — fields Swift wasn't told the call could
touch). Getting a pointer via `withUnsafeMutablePointer(to: &msg.header)`
and then, after the call, reading `msg.data.address` / `msg.data.size`
compiles fine and returns **0 / nil every time** — not a crash, just
silently wrong data — because Swift's optimizer treats those sibling
fields as unmodified by a call it only granted `.header` access to.

This is *very* easy to miss: `mach_msg()` itself reports `KERN_SUCCESS`,
`msgh_id` round-trips correctly, and only the OOL payload fields read as
empty. Confirmed by dumping the raw bytes of the struct with
`withUnsafeBytes(of:)` right after the call — the real data (correct
address, `size: 10`, `descriptor_count: 1`) was sitting right there in
memory; only the typed field reads were lying.

Fix: take the pointer over the *whole* struct's bytes, not just `.header`:

```swift
let kr = withUnsafeMutableBytes(of: &receiveMessage) { raw -> kern_return_t in
    let headerPtr = raw.baseAddress!.assumingMemoryBound(to: mach_msg_header_t.self)
    return mach_msg(headerPtr, ...)
}
```

`withUnsafeMutableBytes(of:)` grants mutable access to the entire value, so
Swift correctly invalidates/re-reads `.body` / `.data` / `.count` afterward.
`MozcClient+MachIPC.swift` does this for both the send and receive calls.

Side note while debugging this: `mach_msg_ool_descriptor_t`'s LP64 layout
is `address, {deallocate,copy,pad1,type} bitfield, size` — `size` comes
*after* the bitfields, not right after `address` like the 32-bit variant
(`<mach/message.h>`, the `#if defined(__LP64__)` branch). Irrelevant if you
always go through the named Swift properties (the Clang importer gets the
real offsets right), but will mislead you if you ever hand-compute byte
offsets while debugging, like we did.
