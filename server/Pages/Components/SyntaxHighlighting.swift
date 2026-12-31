/// Highlights the `<code class="language-…">` blocks of a page with Prism, in
/// the colors of Xcode's default dark theme.
///
/// The colors are the `--color-syntax-*` values of
/// https://github.com/swiftlang/swift-docc-render (`_dark.scss`). Declarations
/// use Xcode's greens for project symbols instead of its blues. To support
/// another language, append its Prism component to
/// `public/scripts/vendors/prism.min.js`.
struct SyntaxHighlighting: HTML {
  let body = HTMLString()

  static var styles: String {
    /* html */
    """
    <style>
      /* Syntax highlighting: Xcode's default dark theme */

      code[class*="language-"] {
        --syntax-plain: rgb(255, 255, 255);
        --syntax-keyword: rgb(255, 122, 178);
        --syntax-string: rgb(255, 129, 112);
        --syntax-number: rgb(217, 201, 124);
        --syntax-comment: rgb(127, 140, 152);
        --syntax-preprocessor: rgb(255, 161, 79);
        --syntax-type-declaration: rgb(172, 242, 228);
        --syntax-other-declaration: rgb(120, 194, 179);
        --syntax-type: rgb(218, 186, 255);
        --syntax-function: rgb(178, 129, 235);

        color: var(--syntax-plain);
      }

      .token.keyword,
      .token.boolean,
      .token.constant {
        color: var(--syntax-keyword);
      }

      .token.string {
        color: var(--syntax-string);
      }

      .token.number {
        color: var(--syntax-number);
      }

      .token.comment {
        color: var(--syntax-comment);
      }

      .token.directive,
      .token.directive-name,
      .token.other-directive {
        color: var(--syntax-preprocessor);
      }

      .token.class-name {
        color: var(--syntax-type);
      }

      .token.function {
        color: var(--syntax-function);
      }

      .token.type-definition {
        color: var(--syntax-type-declaration);
      }

      .token.function-definition,
      .token.variable-definition {
        color: var(--syntax-other-declaration);
      }
    </style>
    """
  }

  static var scripts: String {
    /* html */
    #"""
    <script src="/scripts/vendors/prism.min.js"></script>
    <script>
      // Xcode colors a declared name differently from a use of it.
      Prism.languages.insertBefore('swift', 'function-definition', {
        'type-definition': {
          pattern: /(\b(?:actor|associatedtype|class|enum|protocol|struct|typealias)\s+)(?!(?:func|let|subscript|var)\b)\w+/,
          lookbehind: true
        },
        'variable-definition': {
          pattern: /(\b(?:let|var)\s+)\w+/,
          lookbehind: true
        }
      });
      Prism.languages.swift['function-definition'].pattern = /(\bfunc\s+)(?:\w+|`[^`\r\n]+`)/;
      // Attributes of the language are keywords. Property wrappers, result
      // builders and global actors are types.
      Prism.languages.swift.attribute = [
        { pattern: /@[A-Z]\w*/, alias: 'class-name' },
        { pattern: /@\w+/, alias: 'keyword' }
      ];
      Prism.languages.swift.keyword = [
        /\b(?:any|borrowing|consuming|each|macro|package|sending)\b/,
        /\b(?:iOS|macOS|tvOS|watchOS|visionOS)(?:ApplicationExtension)?\b/,
        Prism.languages.swift.keyword
      ];
      // An all-caps name, such as `HTML`, is a type and not a constant.
      Prism.languages.swift['class-name'] = /\b_?[A-Z]\w*\b/;
      delete Prism.languages.swift.constant;
    </script>
    """#
  }
}
