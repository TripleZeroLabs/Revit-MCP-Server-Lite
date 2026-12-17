using System;
using System.IO;
using System.Net;
using System.Net.Sockets;
using System.Text;
using System.Threading;
using Autodesk.Revit.UI;
using Newtonsoft.Json;
using Newtonsoft.Json.Linq;
using RevitMCPSDK.API.Models.JsonRPC;
using RevitMCPSDK.API.Interfaces;
using RevitMcpLite.Configuration;
using RevitMcpLite.Helpers;
using RevitMcpLite.Utils;

namespace RevitMcpLite.Core
{
    public class SocketService
    {
        private static volatile SocketService _instance;
        private static readonly object _lock = new object();
        private TcpListener _listener;
        private Thread _listenerThread;
        private volatile bool _isRunning;
        // Port range this add-in listens on. Must match server/src/utils/ConnectionManager.ts.
        private const int PortRangeStart = 8090;
        private const int PortRangeEnd = 8099;
        private const string PortFileName = "mcp-port.txt";

        /// <summary>Address the server listens on. Loopback only: not reachable from other machines.</summary>
        public const string Host = "127.0.0.1";

        private int _port = PortRangeStart;
        private UIApplication _uiApp;
        private ICommandRegistry _commandRegistry;
        private ILogger _logger;

        public static SocketService Instance
        {
            get
            {
                if (_instance == null)
                {
                    lock (_lock)
                    {
                        if (_instance == null)
                            _instance = new SocketService();
                    }
                }
                return _instance;
            }
        }

        private SocketService()
        {
            _commandRegistry = new RevitCommandRegistry();
            _logger = new Logger();
        }

        public bool IsRunning => _isRunning;

        public UIApplication UiApplication => _uiApp;

        public int Port => _port;

        // Initialization.
        public void Initialize(UIApplication uiApp)
        {
            _uiApp = uiApp;

            // Initialize ExternalEventManager
            ExternalEventManager.Instance.Initialize(uiApp, _logger);

            // Get the current Revit version.
            var versionAdapter = new RevitMCPSDK.API.Utils.RevitVersionAdapter(_uiApp.Application);
            string currentVersion = versionAdapter.GetRevitVersion();
            _logger.Info("Current Revit version: {0}", currentVersion);



            // Load configuration and register commands.
            ConfigurationManager configManager = new ConfigurationManager(_logger);
            configManager.LoadConfiguration();
            

            // Load commands.
            CommandManager commandManager = new CommandManager(
                _commandRegistry, _logger, configManager, _uiApp);
            commandManager.LoadCommands();

            _logger.Info("Socket service initialized");
        }

        private int FindAvailablePort(int startPort, int endPort)
        {
            for (int port = startPort; port <= endPort; port++)
            {
                try
                {
                    var testListener = new TcpListener(IPAddress.Loopback, port);
                    testListener.Start();
                    testListener.Stop();
                    return port;
                }
                catch (SocketException)
                {
                    McpLogger.Warn("SocketService", $"Port {port} is not available, trying next...");
                }
            }
            return -1;
        }

        private static string GetPortFilePath()
        {
            string pluginDir = Path.GetDirectoryName(typeof(SocketService).Assembly.Location);
            return Path.Combine(pluginDir, PortFileName);
        }

        private void DeletePortFile()
        {
            try
            {
                string portFilePath = GetPortFilePath();
                if (File.Exists(portFilePath))
                    File.Delete(portFilePath);
            }
            catch (Exception ex)
            {
                McpLogger.Error("SocketService", "Failed to delete port file", ex);
            }
        }

        private void WritePortFile(int port)
        {
            try
            {
                string portFilePath = GetPortFilePath();
                File.WriteAllText(portFilePath, port.ToString());
                McpLogger.Info("SocketService", $"Port file written to {portFilePath} with port {port}");
            }
            catch (Exception ex)
            {
                McpLogger.Error("SocketService", "Failed to write port file", ex);
            }
        }

        /// <param name="showErrors">Show a dialog if no port is free. False when starting automatically with Revit.</param>
        public void Start(bool showErrors = true)
        {
            if (_isRunning) return;

            try
            {
                int port = FindAvailablePort(PortRangeStart, PortRangeEnd);
                if (port == -1)
                {
                    McpLogger.Error("SocketService", $"No available port found in range {PortRangeStart}-{PortRangeEnd}");
                    if (showErrors)
                    {
                        TaskDialog.Show("Revit MCP Lite",
                            $"No available port ({PortRangeStart}-{PortRangeEnd}). Close other applications using these ports and try again.");
                    }
                    return;
                }

                _port = port;

                if (port != PortRangeStart)
                {
                    McpLogger.Warn("SocketService", $"Port {PortRangeStart} was not available, falling back to port {port}");
                }

                WritePortFile(port);

                _listener = new TcpListener(IPAddress.Loopback, port);
                _listener.Start();

                _listenerThread = new Thread(ListenForClients)
                {
                    IsBackground = true
                };
                _listenerThread.Start();

                _isRunning = true;
                McpLogger.Info("SocketService", $"Server started on port {port}");
            }
            catch (Exception ex)
            {
                _isRunning = false;
                _listener?.Stop();
                _listener = null;
                McpLogger.Error("SocketService", "Failed to start socket service", ex);
                _logger?.Error($"Failed to start socket service on port {_port}: {ex.Message}");
            }
        }

        public void Stop()
        {
            if (!_isRunning) return;

            McpLogger.Info("SocketService", "Server stopping");

            try
            {
                _isRunning = false;

                _listener?.Stop();
                _listener = null;
                DeletePortFile();

                if(_listenerThread!=null && _listenerThread.IsAlive)
                {
                    _listenerThread.Join(1000);
                }
            }
            catch (Exception ex)
            {
                _logger?.Error($"Error stopping socket service: {ex.Message}");
            }
        }

        private void ListenForClients()
        {
            try
            {
                while (_isRunning)
                {
                    TcpClient client = _listener.AcceptTcpClient();

                    Thread clientThread = new Thread(HandleClientCommunication)
                    {
                        IsBackground = true
                    };
                    clientThread.Start(client);
                }
            }
            catch (SocketException ex)
            {
                if (_isRunning)
                    McpLogger.Error("SocketService", "Socket error in listener", ex);
            }
            catch (Exception ex)
            {
                if (_isRunning)
                    McpLogger.Error("SocketService", "Unexpected error in listener", ex);
            }
        }

        private void HandleClientCommunication(object clientObj)
        {
            TcpClient tcpClient = (TcpClient)clientObj;
            NetworkStream stream = tcpClient.GetStream();
            StringBuilder messageBuffer = new StringBuilder();

            try
            {
                byte[] buffer = new byte[65536];

                while (_isRunning && tcpClient.Connected)
                {
                    int bytesRead = 0;

                    try
                    {
                        bytesRead = stream.Read(buffer, 0, buffer.Length);
                    }
                    catch (IOException)
                    {
                        break;
                    }

                    if (bytesRead == 0)
                        break;

                    messageBuffer.Append(Encoding.UTF8.GetString(buffer, 0, bytesRead));

                    // Process all complete newline-delimited messages in the buffer.
                    string bufferContent = messageBuffer.ToString();
                    int newlineIndex;
                    while ((newlineIndex = bufferContent.IndexOf('\n')) >= 0)
                    {
                        string message = bufferContent.Substring(0, newlineIndex).Trim();
                        bufferContent = bufferContent.Substring(newlineIndex + 1);

                        if (string.IsNullOrEmpty(message))
                            continue;

                        System.Diagnostics.Trace.WriteLine($"Received message: {message}");
                        string response = ProcessJsonRPCRequest(message);

                        // Send response with newline delimiter.
                        byte[] responseData = Encoding.UTF8.GetBytes(response + "\n");
                        stream.Write(responseData, 0, responseData.Length);
                    }

                    messageBuffer.Clear();
                    if (bufferContent.Length > 0)
                        messageBuffer.Append(bufferContent);
                }
            }
            catch (Exception ex)
            {
                McpLogger.Error("SocketService", "Client communication error", ex);
                _logger?.Error($"Error in client communication: {ex.Message}");
            }
            finally
            {
                tcpClient.Close();
            }
        }

        private string ProcessJsonRPCRequest(string requestJson)
        {
            JsonRPCRequest request;

            try
            {
                // Parse JSON-RPC requests.
                request = JsonConvert.DeserializeObject<JsonRPCRequest>(requestJson);

                // Verify that the request format is valid.
                if (request == null || !request.IsValid())
                {
                    return CreateErrorResponse(
                        null,
                        JsonRPCErrorCodes.InvalidRequest,
                        "Invalid JSON-RPC request"
                    );
                }

                // Search for the command in the registry.
                if (!_commandRegistry.TryGetCommand(request.Method, out var command))
                {
                    return CreateErrorResponse(request.Id, JsonRPCErrorCodes.MethodNotFound,
                        $"Method '{request.Method}' not found");
                }

                // Execute command.
                try
                {
                    object result = command.Execute(request.GetParamsObject(), request.Id);
                    return CreateSuccessResponse(request.Id, result);
                }
                catch (Exception ex)
                {
                    McpLogger.Error("SocketService", $"Command '{request.Method}' failed", ex);

                    return CreateErrorResponse(request.Id, JsonRPCErrorCodes.InternalError,
                        $"Command '{request.Method}' failed: {ex.Message}. Check the MCP log for details.");
                }
            }
            catch (JsonException)
            {
                // JSON parsing error.
                return CreateErrorResponse(
                    null,
                    JsonRPCErrorCodes.ParseError,
                    "Invalid JSON"
                );
            }
            catch (Exception ex)
            {
                // Catch other errors produced when processing requests.
                McpLogger.Error("SocketService", "Request processing failed", ex);
                return CreateErrorResponse(
                    null,
                    JsonRPCErrorCodes.InternalError,
                    $"Request processing failed: {ex.Message}. Check the MCP log for details."
                );
            }
        }

        private string CreateSuccessResponse(string id, object result)
        {
            var response = new JsonRPCSuccessResponse
            {
                Id = id,
                Result = result is JToken jToken ? jToken : JToken.FromObject(result)
            };

            return response.ToJson();
        }

        private string CreateErrorResponse(string id, int code, string message, object data = null)
        {
            var response = new JsonRPCErrorResponse
            {
                Id = id,
                Error = new JsonRPCError
                {
                    Code = code,
                    Message = message,
                    Data = data != null ? JToken.FromObject(data) : null
                }
            };

            return response.ToJson();
        }
    }
}
