// Each paragraph stays on one line, as editors wrap prose (MD013 is off).
// A line break after a hard break (backslash or two trailing spaces) is kept.
"use strict";

function walk(tokens, onParagraph) {
  for (const token of tokens) {
    if (token.type === "paragraph") {
      onParagraph(token);
    } else {
      walk(token.children, onParagraph);
    }
  }
}

module.exports = {
  names: ["one-line-paragraphs"],
  description: "Paragraph continues on the next line",
  tags: ["whitespace"],
  parser: "micromark",
  function: (params, onError) => {
    walk(params.parsers.micromark.tokens, (paragraph) => {
      paragraph.children.forEach((child, i) => {
        const previous = paragraph.children[i - 1];
        if (child.type === "lineEnding" && !(previous && previous.type.startsWith("hardBreak"))) {
          onError({ lineNumber: child.startLine + 1, detail: "Join this line to the line above" });
        }
      });
    });
  },
};
