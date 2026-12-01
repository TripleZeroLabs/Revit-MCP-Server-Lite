using Autodesk.Revit.Attributes;
using Autodesk.Revit.DB;
using Autodesk.Revit.UI;
using System;

namespace RevitMcpLite.Core
{
    /// <summary>
    /// Ribbon command: toggles the socket server on and off.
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
                    TaskDialog.Show("Revit MCP Lite", "MCP connection stopped.");
                }
                else
                {
                    service.Initialize(commandData.Application);
                    service.Start();
                    if (service.IsRunning)
                    {
                        TaskDialog.Show("Revit MCP Lite",
                            $"MCP connection started on port {service.Port}.\n\nYour AI client can now reach this Revit session.");
                    }
                }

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
