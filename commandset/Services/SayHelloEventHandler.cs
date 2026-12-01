using System.Threading;
using Autodesk.Revit.UI;
using RevitMCPSDK.API.Interfaces;

namespace RevitMcpLite.CommandSet.Services
{
    /// <summary>
    /// Runs on Revit's UI thread. All Revit API access for a command belongs in
    /// <see cref="Execute"/>; open a Transaction here if you modify the model.
    /// </summary>
    public class SayHelloEventHandler : IExternalEventHandler, IWaitableExternalEventHandler
    {
        private readonly ManualResetEvent _resetEvent = new ManualResetEvent(false);

        public string Message { get; private set; } = "Hello MCP!";

        public string RevitVersion { get; private set; }

        /// <summary>Title of the active document, or null when none is open.</summary>
        public string ActiveDocument { get; private set; }

        public void SetParameters(string message)
        {
            Message = message;
            _resetEvent.Reset();
        }

        public bool WaitForCompletion(int timeoutMilliseconds = 10000)
        {
            return _resetEvent.WaitOne(timeoutMilliseconds);
        }

        public void Execute(UIApplication app)
        {
            try
            {
                RevitVersion = app.Application.VersionName;
                ActiveDocument = app.ActiveUIDocument?.Document?.Title;
            }
            finally
            {
                _resetEvent.Set();
            }
        }

        public string GetName()
        {
            return "Say Hello";
        }
    }
}
