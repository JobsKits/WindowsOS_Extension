// ProjectSetupProcess.cs | 当前任务的实时控制台进程与原始输出
// Created by Jobs on 2026年10月28日，星期三.
using System;
using System.IO;
using System.Text;
using System.Text.RegularExpressions;
using System.Diagnostics;
using System.Collections.Generic;
using System.Collections.Concurrent;
using System.Threading;
namespace Jobs {
 // Only the terminal writer sees these styles. Logs, parsers and the machine queue keep their original strings.
 public sealed class SetupDisplay : TextWriter {
  readonly TextWriter sink;
  readonly bool pubVersion;
  public static volatile bool FlutterVersion;
  static readonly Regex gradle = new Regex(@"^\s*(?:Gradle\s+\d[\w.-]*\s*$|(?:Build time|Revision|Kotlin|Groovy|Ant|(?:Daemon |Launcher )?JVM|OS)\s*:)", RegexOptions.IgnoreCase);
  static readonly Regex flutter = new Regex(@"^\s*\{?\s*""(?:frameworkVersion|frameworkRevision|frameworkCommitDate|repositoryUrl|engineRevision|engineCommitDate|engineContentHash|engineBuildDate|dartSdkVersion|devToolsVersion|flutterVersion|flutterRoot)""\s*:");
  static readonly Regex urls = new Regex(@"(?i)(?:https?|socks[45]h?|ftp)://[^\s<>""'\x1b，。；：！？、（）【】《》「」『』“”‘’]+");
  static readonly Regex rows = new Regex(@"[^\r\n]+");
  const string Blue = "\x1b[94;4m", Green = "\x1b[92m", Normal = "\x1b[0m";

  public SetupDisplay(TextWriter writer) { sink = writer; }
  public SetupDisplay(TextWriter writer, bool pubVersion) : this(writer) { this.pubVersion = pubVersion; }
  public override Encoding Encoding { get { return sink.Encoding; } }
  public override void Flush() { sink.Flush(); }
  public override void Write(char value) { sink.Write(value); }
  public override void Write(char[] buffer, int offset, int count) { Write(new string(buffer, offset, count)); }
  public override void Write(string value) { sink.Write(Display(value)); }
  public override void WriteLine(string value) { sink.WriteLine(Display(value)); }

  // Pub uses one green JSON block, including its URL. The dashboard keeps its own link colors.
  string Display(string value) {
   if (!pubVersion) return Render(value);
   if (String.IsNullOrEmpty(value)) return value;
   return rows.Replace(value, delegate(Match row) {
    string line = row.Value;
    if (!Regex.IsMatch(line, @"^\s*(?:[{}]|""[^""]+""\s*:)")) return line;
    return Green + urls.Replace(line, "\x1b[4m$&\x1b[24m") + Normal;
   });
  }

  public static bool VersionLine(string line) {
   if (gradle.IsMatch(line) || flutter.IsMatch(line)) return true;
   if (!FlutterVersion) return false;
   string text = line.TrimStart();
   return text.StartsWith("{") || text.StartsWith("}") || text.StartsWith("\"");
  }
  public static MatchCollection Links(string line) { return urls.Matches(line); }
  public static int LinkLength(string link) {
   int length = link.TrimEnd('.', ',', ';', ':', '!', '?').Length;
   foreach (string pair in new string[] {"()", "[]", "{}"}) {
    if (length == 0 || link[length - 1] != pair[1]) continue;
    int balance = 0;
    for (int i = 0; i < length; i++) {
     if (link[i] == pair[0]) balance++;
     if (link[i] == pair[1]) balance--;
    }
    while (balance < 0 && length > 0 && link[length - 1] == pair[1]) { length--; balance++; }
   }
   return length;
  }
  public static string Render(string value) {
   if (String.IsNullOrEmpty(value)) return value;
   return rows.Replace(value, delegate(Match row) {
    string line = row.Value;
    // The shared PowerShell prompt has already calculated URL boundaries and restored its SGR context.
    if (line.Contains("\x1b[32;4m")) return line.Replace("\x1b[32;4m", Blue);
    bool version = VersionLine(line);
    string styled = urls.Replace(line, delegate(Match match) {
     int length = LinkLength(match.Value);
     return Blue + match.Value.Substring(0, length) + "\x1b[24;39m" + (version ? Green : "") + match.Value.Substring(length);
    });
    return version ? Green + styled + Normal : styled;
   });
  }
 }
 public sealed class SetupProcess : IDisposable {
  readonly Process process = new Process();
  readonly object gate = new object();
  readonly StringBuilder output = new StringBuilder();
  readonly StringBuilder errors = new StringBuilder();
  readonly ConcurrentQueue<string> lines = new ConcurrentQueue<string>();
  readonly string raw;
  readonly System.Threading.ManualResetEvent outDone = new System.Threading.ManualResetEvent(false);
  readonly System.Threading.ManualResetEvent errDone = new System.Threading.ManualResetEvent(false);
  public string OutputFailure { get; private set; }
  public SetupProcess(ProcessStartInfo start, string rawFile, bool input) {
   raw = rawFile; start.RedirectStandardOutput = true; start.RedirectStandardError = true;
   start.RedirectStandardInput = input; start.UseShellExecute = false; start.CreateNoWindow = true;
   start.StandardOutputEncoding = new UTF8Encoding(false); start.StandardErrorEncoding = new UTF8Encoding(false);
   process.StartInfo = start;

  }
  void Receive(string line, bool error) {
   if (line == null) { (error ? errDone : outDone).Set(); return; }
   lock(gate) {
    (error ? errors : output).AppendLine(line);
    try { if (!String.IsNullOrEmpty(raw)) File.AppendAllText(raw, line + Environment.NewLine, new UTF8Encoding(false)); } catch(Exception exception) { OutputFailure = exception.Message; }
    (error ? Console.Error : Console.Out).WriteLine(line);
    lines.Enqueue(line);
   }
  }
  // Keep original bytes separately so an external tool's legacy code page cannot lose evidence.
  sealed class RecordedStream : Stream {
   readonly Stream input; readonly FileStream recording;
   public RecordedStream(Stream source, string path) { input = source; if (!String.IsNullOrEmpty(path)) recording = new FileStream(path, FileMode.Append, FileAccess.Write, FileShare.ReadWrite); }
   public override int Read(byte[] buffer, int offset, int count) { int length=input.Read(buffer,offset,count); if(recording!=null && length>0) { recording.Write(buffer,offset,length); recording.Flush(); } return length; }
   public override bool CanRead { get { return true; } } public override bool CanSeek { get { return false; } } public override bool CanWrite { get { return false; } }
   public override long Length { get { throw new NotSupportedException(); } } public override long Position { get { throw new NotSupportedException(); } set { throw new NotSupportedException(); } }
   public override void Flush() {} public override long Seek(long offset,SeekOrigin origin) { throw new NotSupportedException(); } public override void SetLength(long value) { throw new NotSupportedException(); } public override void Write(byte[] buffer,int offset,int count) { throw new NotSupportedException(); }
   protected override void Dispose(bool disposing) { if(disposing) { if(recording!=null) recording.Dispose(); input.Dispose(); } base.Dispose(disposing); }
  }
  void Pump(Stream source, bool error) {
   try {
    string file = String.IsNullOrEmpty(raw) ? null : raw + (error ? ".stderr.bin" : ".stdout.bin");
    using(var stream=new RecordedStream(source,file)) using(var reader=new StreamReader(stream,new UTF8Encoding(false),true)) {
     string line; while((line=reader.ReadLine())!=null) Receive(line,error);
    }
   } catch(Exception exception) { OutputFailure=exception.Message; }
   finally { Receive(null,error); }
  }
  public void Start() {
   if (!process.Start()) throw new InvalidOperationException("Unable to start process");
   Thread stdout=new Thread(delegate() { Pump(process.StandardOutput.BaseStream,false); }); stdout.IsBackground=true; stdout.Start();
   Thread stderr=new Thread(delegate() { Pump(process.StandardError.BaseStream,true); }); stderr.IsBackground=true; stderr.Start();
  }
  public int Id { get { return process.Id; } }
  public bool HasExited { get { return process.HasExited; } }
  public int ExitCode { get { return process.ExitCode; } }
  // STA Windows PowerShell cannot WaitAll multiple handles; share one bounded budget instead.
  public bool Drain(int timeout) {
   Stopwatch clock=Stopwatch.StartNew();
   if (!outDone.WaitOne(timeout)) return false;
   int remaining=timeout < 0 ? Timeout.Infinite : Math.Max(0,timeout-(int)Math.Min(Int32.MaxValue,clock.ElapsedMilliseconds));
   return errDone.WaitOne(remaining);
  }
  public string StdOut { get { lock(gate) return output.ToString(); } }
  public string StdErr { get { lock(gate) return errors.ToString(); } }
  public string[] TakeLines() { List<string> result = new List<string>(); string line; while(lines.TryDequeue(out line)) result.Add(line); return result.ToArray(); }
  public void Send(string text) { process.StandardInput.WriteLine(text); process.StandardInput.Flush(); }
  public void Dispose() { process.Dispose(); }
 }
}
