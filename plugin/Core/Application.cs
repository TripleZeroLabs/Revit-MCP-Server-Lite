using System;
using System.IO;
using System.Reflection;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using Autodesk.Revit.UI;
using RevitMcpLite.Helpers;

namespace RevitMcpLite.Core
{
    /// <summary>
    /// Add-in entry point. Adds one ribbon button that turns the local socket
    /// server (the endpoint the MCP server connects to) on and off.
    /// </summary>
    public class Application : IExternalApplication
    {
        private static PushButton _serverButton;

        public Result OnStartup(UIControlledApplication application)
        {
            var pluginDir = Path.GetDirectoryName(typeof(Application).Assembly.Location);
            McpLogger.Initialize(pluginDir);
            McpLogger.Info("Application", "Add-in starting");

            RibbonPanel panel = application.CreateRibbonPanel("Revit MCP Lite");

            var buttonData = new PushButtonData(
                "ID_EXCMD_TOGGLE_REVIT_MCP_LITE",
                "MCP\r\nServer",
                Assembly.GetExecutingAssembly().Location,
                "RevitMcpLite.Core.MCPServiceConnection");

            _serverButton = panel.AddItem(buttonData) as PushButton;
            UpdateServerButton(false);

            return Result.Succeeded;
        }

        public Result OnShutdown(UIControlledApplication application)
        {
            try
            {
                if (SocketService.Instance.IsRunning)
                {
                    SocketService.Instance.Stop();
                }
            }
            catch (Exception ex)
            {
                System.Diagnostics.Trace.WriteLine($"[RevitMcpLite] Error during shutdown: {ex.Message}");
            }

            return Result.Succeeded;
        }

        /// <summary>
        /// Makes the ribbon button show whether the server is on or off.
        /// </summary>
        public static void UpdateServerButton(bool isOn)
        {
            if (_serverButton == null) return;

            try
            {
                string state = isOn ? "on" : "off";
                _serverButton.Image = LoadIcon($"server-{state}-16.png");
                _serverButton.LargeImage = LoadIcon($"server-{state}-32.png");
                _serverButton.ToolTip = isOn
                    ? "The MCP server is on. Click to turn it off."
                    : "The MCP server is off. Click to turn it on so AI clients can reach this Revit session.";
            }
            catch (Exception ex)
            {
                McpLogger.Error("Application", "Failed to update ribbon button", ex);
            }
        }

        private static ImageSource LoadIcon(string fileName)
        {
            return new BitmapImage(new Uri(
                $"/RevitMcpLite;component/Core/Resources/{fileName}", UriKind.RelativeOrAbsolute));
        }
    }
}
