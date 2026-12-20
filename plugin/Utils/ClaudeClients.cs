using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Threading.Tasks;
using Newtonsoft.Json.Linq;
using RevitMcpLite.Helpers;

namespace RevitMcpLite.Utils
{
    /// <summary>One Claude found on this computer, as reported by the MCP server.</summary>
    public class ClaudeClient
    {
        public string Label { get; set; }
        /// <summary>connected, custom, not-connected or unreadable (server\src\clients.ts).</summary>
        public string State { get; set; }
        public string Message { get; set; }

        /// <summary>Claude will start the server: nothing left to do for this one.</summary>
        public bool IsConnected => State == "connected" || State == "custom";
    }

    /// <summary>
    /// Asks the installed MCP server which Claude clients list it in their settings, and has it
    /// add itself where it is missing. The server owns that logic (it also runs from the
    /// installer); this only starts it: node.exe index.mjs --client-status | --connect-clients.
    /// </summary>
    public static class ClaudeClients
    {
        // Where the MSI puts the server. A build deployed with build-dev.ps1 alone has none.
        private static string ServerFolder => Path.Combine(
            Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
            "RevitMcpLite",
            "server");

        private static string NodePath => Path.Combine(ServerFolder, "node.exe");
        private static string ScriptPath => Path.Combine(ServerFolder, "index.mjs");

        public static bool ServerInstalled => File.Exists(NodePath) && File.Exists(ScriptPath);

        public static Task<List<ClaudeClient>> GetStatusAsync() => Task.Run(() => Run("--client-status"));

        public static Task<List<ClaudeClient>> ConnectAsync() => Task.Run(() => Run("--connect-clients"));

        /// <summary>Runs the server with one flag and reads its JSON report; null if that failed.</summary>
        private static List<ClaudeClient> Run(string flag)
        {
            try
            {
                var start = new ProcessStartInfo
                {
                    FileName = NodePath,
                    Arguments = $"\"{ScriptPath}\" {flag}",
                    UseShellExecute = false,
                    CreateNoWindow = true,
                    RedirectStandardOutput = true,
                };
                using (var process = Process.Start(start))
                {
                    // Read before waiting: a full output buffer would otherwise block the server.
                    Task<string> output = process.StandardOutput.ReadToEndAsync();
                    if (!process.WaitForExit(20000))
                    {
                        try { process.Kill(); } catch (Exception) { }
                        McpLogger.Error("ClaudeClients", $"The MCP server did not answer {flag} in time");
                        return null;
                    }

                    var clients = new List<ClaudeClient>();
                    foreach (JToken item in JObject.Parse(output.Result)["clients"] ?? new JArray())
                    {
                        clients.Add(new ClaudeClient
                        {
                            Label = (string)item["label"],
                            State = (string)item["state"],
                            Message = (string)item["message"],
                        });
                    }
                    return clients;
                }
            }
            catch (Exception ex)
            {
                McpLogger.Error("ClaudeClients", $"Could not run the MCP server with {flag}", ex);
                return null;
            }
        }
    }
}
