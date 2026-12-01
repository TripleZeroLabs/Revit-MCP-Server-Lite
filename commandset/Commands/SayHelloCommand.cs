using System;
using Autodesk.Revit.UI;
using Newtonsoft.Json.Linq;
using RevitMCPSDK.API.Base;
using RevitMcpLite.CommandSet.Services;

namespace RevitMcpLite.CommandSet.Commands
{
    /// <summary>
    /// Sample command and connection check. Copy this file (and its event handler)
    /// as the starting point for your own tools.
    ///
    /// A command receives the JSON parameters sent by the MCP server, hands the
    /// Revit API work to an external event handler (so it runs on Revit's UI
    /// thread), waits for it, and returns an object that is serialized back.
    /// </summary>
    public class SayHelloCommand : ExternalEventCommandBase
    {
        private static readonly object _executionLock = new object();
        private SayHelloEventHandler _handler => (SayHelloEventHandler)Handler;

        /// <summary>
        /// Must match the method name the MCP server sends and the
        /// "commandName" entry in commandRegistry.json.
        /// </summary>
        public override string CommandName => "say_hello";

        public SayHelloCommand(UIApplication uiApp)
            : base(new SayHelloEventHandler(), uiApp)
        {
        }

        public override object Execute(JObject parameters, string requestId)
        {
            lock (_executionLock)
            {
                string message = parameters?["message"]?.ToString();
                if (string.IsNullOrEmpty(message))
                    message = "Hello MCP!";

                _handler.SetParameters(message);

                if (!RaiseAndWaitForCompletion(15000))
                    throw new TimeoutException("say_hello timed out waiting for Revit");

                return new
                {
                    success = true,
                    message = _handler.Message,
                    revitVersion = _handler.RevitVersion,
                    activeDocument = _handler.ActiveDocument
                };
            }
        }
    }
}
