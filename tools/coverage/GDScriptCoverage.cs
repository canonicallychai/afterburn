using System;
using System.Collections.Generic;
using System.Text;
using System.Text.RegularExpressions;

// A lexical instrumenter. Godot still parses and validates the rewritten files.
public static class GDScriptCoverage
{
    private const string Astral = @"[\uD800-\uDBFF][\uDC00-\uDFFF]";
    private const string IdentifierStart = @"[_\p{L}\p{Nl}\u1885\u1886\u2118\u212E\u309B\u309C]";
    private const string Identifier = "(?:" + IdentifierStart + "|" + Astral + ")(?:" + IdentifierStart
        + @"|[\p{Mn}\p{Mc}\p{Nd}\p{Pc}\u00B7\u0387\u1369-\u1371\u19DA\u200C\u200D]|" + Astral + ")*";
    private static readonly Regex Lex = new Regex(
        @"(?<skip>#[^\r\n]*|\\(?:\r\n|\r|\n))|(?<literal>" + Strings('"') + "|" + Strings('\'') +
        @")|(?<newline>\r\n|\r|\n)|(?<identifier>" + Identifier + @")|[^\s]", RegexOptions.Compiled);
    private static readonly Regex Newlines = new Regex("\r\n|\r|\n");

    public sealed class Declaration
    {
        public string Name { get; internal set; }
        public int Line { get; internal set; }
        public bool HasBody { get; internal set; }
        internal int InsertAt, RemoveLength, FunctionToken;
        internal string Indent;
        internal bool Inline;
    }

    public sealed class Result
    {
        public string Source { get; internal set; }
        public List<Declaration> Declarations { get; internal set; }
    }

    private static string Strings(char delimiter)
    {
        string quote = delimiter.ToString();
        string triple = new string(delimiter, 3);
        return triple + @"(?:\\[\s\S]|(?!" + triple + @")[^\\])*" + triple
            + "|" + quote + @"(?:\\[\s\S]|[^\\\r\n" + quote + @"])*" + quote;
    }

    public static Result Instrument(string source, string path, string runId, int firstId)
    {
        var tokens = new List<Match>();
        foreach (Match token in Lex.Matches(source))
            if (!token.Groups["skip"].Success)
                tokens.Add(token);

        var lineStarts = new List<int> { 0 };
        var breaks = Newlines.Matches(source);
        foreach (Match lineBreak in breaks)
            lineStarts.Add(lineBreak.Index + lineBreak.Length);
        string newline = breaks.Count > 0 ? breaks[0].Value : "\n";

        var declarations = new List<Declaration>();
        string indentUnit = null;
        int depth = 0;
        bool atStatementStart = true;
        for (int i = 0; i < tokens.Count; i++)
        {
            Match token = tokens[i];
            if (token.Groups["newline"].Success)
            {
                atStatementStart = depth == 0;
                continue;
            }
            if (atStatementStart && depth == 0)
            {
                string indent = IndentAt(source, lineStarts, token.Index);
                if (indentUnit == null && indent.Length > 0)
                    indentUnit = indent[0] == '\t' ? "\t" : "    ";
                Declaration declaration = ReadDeclaration(source, path, lineStarts, tokens, i, indent);
                if (declaration != null)
                {
                    declarations.Add(declaration);
                    i = declaration.FunctionToken;
                    token = tokens[i];
                }
            }
            if (IsOpen(token.Value)) depth++;
            if (IsClose(token.Value)) depth--;
            atStatementStart = depth == 0 && token.Value == ";";
        }

        // Rewrite back to front to retain every original character offset until it is used.
        int id = firstId + declarations.FindAll(declaration => declaration.HasBody).Count;
        var output = new StringBuilder(source);
        for (int i = declarations.Count - 1; i >= 0; i--)
        {
            Declaration declaration = declarations[i];
            if (!declaration.HasBody) continue;
            id--;
            string indent = declaration.Indent;
            string step = indent.Length != 0 ? (indent[0] == '\t' ? "\t" : "    ") : (indentUnit ?? "    ");
            if (declaration.Inline) indent += step;
            string key = "_afterburn_cov_" + runId + "_" + id;
            string probe = indent + "if not Engine.has_meta(\"" + key + "\"):" + newline
                + indent + step + "Engine.set_meta(\"" + key + "\", true)" + newline
                + indent + step + "print(\"AFTERBURN_FUNCTION_HIT:" + runId + ":" + id + "\")" + newline;
            if (declaration.Inline) probe = newline + probe + indent;
            output.Remove(declaration.InsertAt, declaration.RemoveLength);
            output.Insert(declaration.InsertAt, probe);
        }
        return new Result { Source = output.ToString(), Declarations = declarations };
    }

    private static Declaration ReadDeclaration(string source, string path, List<int> lines, List<Match> tokens, int start, string indent)
    {
        int i = start;
        bool abstractMethod = false;
        while (Is(tokens, i, "@"))
        {
            i++;
            if (i >= tokens.Count || !tokens[i].Groups["identifier"].Success) return null;
            abstractMethod |= tokens[i++].Value == "abstract";
            if (Is(tokens, i, "(")) i = EndOfGroup(tokens, i);
            while (IsNewline(tokens, i)) i++;
        }
        if (Is(tokens, i, "static")) i++;
        if (!Is(tokens, i, "func")) return null;
        int functionToken = i;
        int line = LineIndex(lines, tokens[i].Index) + 1;
        i++;
        if (i >= tokens.Count || !tokens[i].Groups["identifier"].Success) return null;
        string name = tokens[i++].Value;
        if (!Is(tokens, i, "(")) throw Unsupported(path, line);
        i = EndOfGroup(tokens, i);
        if (Is(tokens, i, "-") && Is(tokens, i + 1, ">"))
        {
            i += 2;
            while (i < tokens.Count && !IsNewline(tokens, i) && !Is(tokens, i, ":") && !Is(tokens, i, ";"))
                i = IsOpen(tokens[i].Value) ? EndOfGroup(tokens, i) : i + 1;
        }
        var declaration = new Declaration { Name = name, Line = line, FunctionToken = functionToken };
        if (abstractMethod && (i == tokens.Count || IsNewline(tokens, i) || Is(tokens, i, ";"))) return declaration;
        if (!Is(tokens, i, ":")) throw Unsupported(path, line);
        int afterColon = tokens[i++].Index + 1;
        declaration.HasBody = true;
        declaration.Inline = !IsNewline(tokens, i);
        while (IsNewline(tokens, i)) i++;
        if (i >= tokens.Count) throw Unsupported(path, line);
        int body = tokens[i].Index;
        if (declaration.Inline)
        {
            declaration.InsertAt = afterColon;
            declaration.RemoveLength = body - afterColon;
            declaration.Indent = indent;
        }
        else
        {
            declaration.InsertAt = lines[LineIndex(lines, body)];
            declaration.Indent = IndentAt(source, lines, body);
            if (declaration.Indent.Length <= indent.Length) throw Unsupported(path, line);
        }
        return declaration;
    }

    private static int EndOfGroup(List<Match> tokens, int start)
    {
        int depth = 0;
        for (int i = start; i < tokens.Count; i++)
        {
            string token = tokens[i].Value;
            if (IsOpen(token)) depth++;
            if (IsClose(token) && --depth == 0) return i + 1;
        }
        return tokens.Count;
    }

    private static bool IsOpen(string value) { return value == "(" || value == "[" || value == "{"; }
    private static bool IsClose(string value) { return value == ")" || value == "]" || value == "}"; }
    private static bool Is(List<Match> tokens, int i, string value) { return i < tokens.Count && tokens[i].Value == value; }
    private static bool IsNewline(List<Match> tokens, int i) { return i < tokens.Count && tokens[i].Groups["newline"].Success; }

    private static int LineIndex(List<int> starts, int offset)
    {
        int index = starts.BinarySearch(offset);
        return index >= 0 ? index : ~index - 1;
    }

    private static string IndentAt(string source, List<int> starts, int offset)
    {
        int start = starts[LineIndex(starts, offset)];
        int end = start;
        while (end < offset && (source[end] == ' ' || source[end] == '\t')) end++;
        return source.Substring(start, end - start);
    }

    private static Exception Unsupported(string path, int line)
    {
        return new FormatException("Unsupported named function declaration or missing body in " + path + ":" + line + ".");
    }
}
