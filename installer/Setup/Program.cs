using System;
using System.Diagnostics;
using System.IO;
using System.IO.Compression;
using System.Linq;
using System.Runtime.InteropServices;
using System.Text;

namespace RevitMcpLite.Setup
{
    /// <summary>
    /// Unpacks the embedded release folder (payload.zip) to a temp folder, runs install.ps1
    /// from it in this console window, and passes its arguments and exit code through.
    /// All the install logic lives in install.ps1.
    /// </summary>
    internal static class Program
    {
        private static int Main(string[] args)
        {
            Console.Title = "Revit MCP Lite Setup";

            // Double-clicked from Explorer: this console exists only for us and closes when we exit,
            // so keep it open at the end. Run from a terminal: don't wait.
            bool ownsConsole = GetConsoleProcessList(new uint[2], 2) == 1;

            string workDir = Path.Combine(Path.GetTempPath(), "RevitMcpLite-Setup-" + Guid.NewGuid().ToString("N").Substring(0, 8));
            int exitCode;
            try
            {
                Console.WriteLine("Unpacking Revit MCP Lite...");
                using (Stream payload = typeof(Program).Assembly.GetManifestResourceStream("payload.zip"))
                {
                    if (payload == null) throw new InvalidOperationException("This setup file is damaged (no payload). Download it again.");
                    using (var zip = new ZipArchive(payload, ZipArchiveMode.Read))
                    {
                        zip.ExtractToDirectory(workDir);
                    }
                }

                string script = Path.Combine(workDir, "install.ps1");
                var scriptArgs = new[] { "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", script }
                    .Concat(args)
                    .Concat(ownsConsole ? new[] { "-Pause" } : new string[0]);

                var startInfo = new ProcessStartInfo
                {
                    // Full path, so a powershell.exe elsewhere on PATH or in the current folder is never used.
                    FileName = Path.Combine(Environment.SystemDirectory, @"WindowsPowerShell\v1.0\powershell.exe"),
                    Arguments = string.Join(" ", scriptArgs.Select(QuoteArgument)),
                    WorkingDirectory = workDir,
                    UseShellExecute = false,
                };

                using (Process process = Process.Start(startInfo))
                {
                    process.WaitForExit();
                    exitCode = process.ExitCode;
                }
            }
            catch (Exception ex)
            {
                Console.ForegroundColor = ConsoleColor.Red;
                Console.WriteLine();
                Console.WriteLine("Setup failed: " + ex.Message);
                Console.ResetColor();
                if (ownsConsole)
                {
                    Console.Write("Press Enter to close");
                    Console.ReadLine();
                }
                exitCode = 1;
            }
            finally
            {
                try
                {
                    if (Directory.Exists(workDir)) Directory.Delete(workDir, true);
                }
                catch (Exception)
                {
                    // Best effort: Windows cleans the temp folder eventually.
                }
            }

            return exitCode;
        }

        /// <summary>Quotes one argument using the Windows command-line rules (CommandLineToArgvW).</summary>
        private static string QuoteArgument(string arg)
        {
            if (arg.Length > 0 && arg.IndexOfAny(new[] { ' ', '\t', '"' }) < 0) return arg;

            var sb = new StringBuilder("\"");
            int backslashes = 0;
            foreach (char c in arg)
            {
                if (c == '\\')
                {
                    backslashes++;
                    continue;
                }
                if (c == '"')
                {
                    sb.Append('\\', backslashes * 2 + 1);
                }
                else
                {
                    sb.Append('\\', backslashes);
                }
                backslashes = 0;
                sb.Append(c);
            }
            sb.Append('\\', backslashes * 2);
            sb.Append('"');
            return sb.ToString();
        }

        [DllImport("kernel32.dll", SetLastError = true)]
        private static extern uint GetConsoleProcessList(uint[] processList, uint processCount);
    }
}
