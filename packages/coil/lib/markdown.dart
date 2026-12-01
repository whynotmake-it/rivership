/// Coil's [CoilMarkdown] and [SliverCoilMarkdown]: GitHub-flavored markdown
/// for reading, built for text that streams in and long standalone documents.
///
/// Uses `package:turns/markdown.dart` for incremental streaming parsing and
/// completion ([CoilMarkdownSession], [completeMarkdown], [markdownBoundary]),
/// plus Coil's foundation, primitives and button.
///
/// @docImport 'package:coil/markdown.dart';
library;

export 'src/components/markdown/markdown.dart';
export 'src/components/markdown/markdown_session.dart';
export 'src/components/markdown/markdown_style.dart';
