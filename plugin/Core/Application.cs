using System;
using System.IO;
using System.Reflection;
using System.Windows.Media.Imaging;
using Autodesk.Revit.UI;
using RevitMcpLite.Helpers;

namespace RevitMcpLite.Core
{
    /// <summary>
    /// Add-in entry point. Adds one ribbon button that starts/stops the local
    /// socket server the MCP server connects to.
    /// </summary>
    public class Application : IExternalApplication
    {
        public Result OnStartup(UIControlledApplication application)
        {
            var pluginDir = Path.GetDirectoryName(typeof(Application).Assembly.Location);
            McpLogger.Initialize(pluginDir);
            McpLogger.Info("Application", "Add-in starting");

            RibbonPanel panel = application.CreateRibbonPanel("Revit MCP Lite");

            var toggle = new PushButtonData(
                "ID_EXCMD_TOGGLE_REVIT_MCP_LITE",
                "MCP\r\nSwitch",
                Assembly.GetExecutingAssembly().Location,
                "RevitMcpLite.Core.MCPServiceConnection");
            toggle.ToolTip = "Start / stop the MCP connection for this Revit session";
            toggle.Image = new BitmapImage(new Uri("/RevitMcpLite;component/Core/Resources/icon-16.png", UriKind.RelativeOrAbsolute));
            toggle.LargeImage = new BitmapImage(new Uri("/RevitMcpLite;component/Core/Resources/icon-32.png", UriKind.RelativeOrAbsolute));
            panel.AddItem(toggle);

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
    }
}
