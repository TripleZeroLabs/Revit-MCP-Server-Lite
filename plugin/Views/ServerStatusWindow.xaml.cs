using System;
using System.Windows;
using System.Windows.Input;
using System.Windows.Interop;
using System.Windows.Media;
using System.Windows.Shapes;
using RevitMcpLite.Configuration;
using TripleZeroLabs.Os2;

namespace RevitMcpLite.Views
{
    /// <summary>
    /// Shown after the MCP server is turned on or off from the ribbon.
    /// When on, it shows the server address (with a copy button) and what to do next.
    /// </summary>
    public partial class ServerStatusWindow : Window
    {
        private const string CheckGlyph = "M 3 8.5 L 6.5 12 L 13 4.5";

        private readonly string _address;
        private readonly UserSettings _settings = UserSettings.Load();

        public ServerStatusWindow(bool isOn, string address)
        {
            // Apply the OS2 theme to this window only (never to Revit's application
            // resources). Must run before InitializeComponent so the styles resolve.
            Os2Theme.Apply(this);
            InitializeComponent();

            _address = address;
            AutoStartBox.IsChecked = _settings.AutoStart;

            if (isOn)
            {
                AddressBox.Text = address;
            }
            else
            {
                TitleText.Text = "The Revit MCP Server is now off.";
                SummaryText.Text = "AI clients can no longer reach this Revit session. Click MCP Server on the ribbon to turn it back on.";
                StatusDot.SetResourceReference(Shape.FillProperty, Os2ResourceKey.Brush.Danger);
                OnSection.Visibility = Visibility.Collapsed;
            }
        }

        /// <summary>
        /// Shows the window as a dialog centered on the Revit main window.
        /// </summary>
        public static void ShowStatus(IntPtr ownerHandle, bool isOn, string address)
        {
            var window = new ServerStatusWindow(isOn, address);
            new WindowInteropHelper(window).Owner = ownerHandle;
            window.ShowDialog();
        }

        private void OnCopy(object sender, RoutedEventArgs e)
        {
            try
            {
                Clipboard.SetDataObject(_address, true);

                CopyGlyph.Data = Geometry.Parse(CheckGlyph);
                CopyGlyph.SetResourceReference(Shape.StrokeProperty, Os2ResourceKey.Brush.Success);
                AddressHint.Text = "Address copied to the clipboard.";
                AddressHint.SetResourceReference(System.Windows.Controls.TextBlock.ForegroundProperty, Os2ResourceKey.Brush.Success);
            }
            catch (Exception)
            {
                // The clipboard can be locked by another application: let the user copy by hand.
                AddressHint.Text = "Could not copy automatically. Select the address and press Ctrl+C.";
                AddressBox.Focus();
                AddressBox.SelectAll();
            }
        }

        private void OnAutoStartChanged(object sender, RoutedEventArgs e)
        {
            bool autoStart = AutoStartBox.IsChecked == true;
            if (autoStart == _settings.AutoStart) return;

            _settings.AutoStart = autoStart;
            _settings.Save();
        }

        private void OnClose(object sender, RoutedEventArgs e)
        {
            Close();
        }

        // The window has no title bar, so let the user drag it by its background.
        private void OnDragWindow(object sender, MouseButtonEventArgs e)
        {
            if (e.ButtonState == MouseButtonState.Pressed)
            {
                try { DragMove(); } catch (InvalidOperationException) { }
            }
        }
    }
}
