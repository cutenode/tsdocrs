# tsdocrs

A [TSDoc](https://tsdoc.org) parser compiled to WebAssembly. It's [tsdocrs](https://github.com/cutenode/tsdocrs), a Rust port of [`@microsoft/tsdoc`](https://github.com/microsoft/tsdoc)'s parser, and gives the same tree of doc nodes and the same messages, with TSDoc's own message ids and texts. The package is one wasm file that runs wherever Node runs, so nothing downloads a native binary per platform.

Docs and benchmarks: <https://cutenode.io/tsdocrs/>

## Install

```sh
npm install tsdocrs
```

Node 22 or newer. CommonJS, with TypeScript types.

## Parse a comment

```js
const { parse } = require("tsdocrs");

const { lines, messages, docComment } = parse("/**\n * Adds.\n * @bogus\n */");
```

`messages` holds what `@microsoft/tsdoc` would put in `ParserContext.log`, with the same ids and texts:

```json
[
  {
    "messageId": "tsdoc-undefined-tag",
    "text": "(3,4): The TSDoc tag \"@bogus\" is not defined in this configuration",
    "unformattedText": "The TSDoc tag \"@bogus\" is not defined in this configuration",
    "pos": 16,
    "end": 22
  }
]
```

`lines` is the text of each line of the comment, here `["Adds.", "@bogus"]`. `docComment` is the tree: a `Comment` node whose children sit in `nodes`, in TSDoc's order.

```js
{
  kind: "Comment",
  nodes: [
    {
      kind: "Section",
      nodes: [
        {
          kind: "Paragraph",
          nodes: [
            {
              kind: "PlainText",
              text: "Adds.",
              nodes: [{ kind: "Excerpt", excerptKind: "PlainText", pos: 7, end: 12 }],
            },
            {
              kind: "SoftBreak",
              nodes: [{ kind: "Excerpt", excerptKind: "SoftBreak", content: "\n", pos: 12, end: 12 }],
            },
            {
              kind: "BlockTag",
              tagName: "@bogus",
              nodes: [{ kind: "Excerpt", excerptKind: "BlockTag", pos: 16, end: 22 }],
            },
            {
              kind: "SoftBreak",
              nodes: [{ kind: "Excerpt", excerptKind: "SoftBreak", content: "\n", pos: 22, end: 22 }],
            },
          ],
        },
      ],
    },
  ],
}
```

Every node has a `kind`, the name of TSDoc's `DocNodeKind`, and the fields of that kind (`tagName`, `parameterName`, `urlDestination` and so on). An `Excerpt` is the run of the comment a node was read from. Offsets are UTF-16 code units, as JavaScript strings index, so an excerpt on one line leaves its text to `text.slice(pos, end)`, and one across lines carries it as `content`. `parse` throws where `@microsoft/tsdoc` throws, with the same message.

The second argument takes a tsdoc.json's settings, without `extends`:

```js
parse(text, { tagDefinitions: [{ tagName: "@bogus", syntaxKind: "block" }] }).messages; // []
```

## The other calls

- `check(text, settings?)` gives the same `messages`, plus every tag the parser read as `{ tagName, inline, pos, end }`, without the tree. For a linter that only reports messages, it's the cheaper call.
- `parseTree(text, settings?)` gives what `parse` does, with a tree that reads its nodes from the parse's buffers as they're used. A node's `toJSON()` gives the plain objects above.
- `parseMany(texts, settings?)` runs `parseTree` over a list of comments in one call. A comment TSDoc throws on is an `Error` in its place.
- `emit(text, settings?)` parses the comment and writes it back out as TSDoc, normalized, as `DocComment.emitAsTsdoc()` does.

## More

The Rust crate, how it's tested against TSDoc's own suite, and the benchmarks against `@microsoft/tsdoc` are in the [repository](https://github.com/cutenode/tsdocrs). MIT, as a port of Microsoft's MIT-licensed `@microsoft/tsdoc`; the repository's [LICENSE](https://github.com/cutenode/tsdocrs/blob/main/LICENSE) carries both notices.
