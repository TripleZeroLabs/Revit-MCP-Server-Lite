using Autodesk.Revit.Attributes;
using Autodesk.Revit.DB;
using Autodesk.Revit.UI;
using RevitMcpLite.Views;
using System;

namespace RevitMcpLite.Core
{
    /// <summary>
    /// Ribbon command: turns the socket server on or off and tells the user the result.
    /// </summary>
    [Transaction(TransactionMode.Manual)]
    public class MCPServiceConnection : IExternalCommand
    {
        public Result Execute(ExternalCommandData commandData, ref string message, ElementSet elements)
        {
            try
            {
                SocketService service = SocketService.Instance;

                if (service.IsRunning)
                {
                    service.Stop();
                }
                else
                {
                    service.Initialize(commandData.Application);
                    service.Start();

                    // Start() reports its own error (for example, no free port).
                    if (!service.IsRunning)
                        return Result.Failed;
                }

                Application.UpdateServerButton(service.IsRunning);
                ServerStatusWindow.ShowStatus(
                    commandData.Application.MainWindowHandle,
                    service.IsRunning,
                    $"{SocketService.Host}:{service.Port}");

                return Result.Succeeded;
            }
            catch (Exception ex)
            {
                message = ex.Message;
                return Result.Failed;
            }
        }
    }
}
