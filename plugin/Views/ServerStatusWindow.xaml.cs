using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Interop;
using System.Windows.Media;
using System.Windows.Shapes;
using RevitMcpLite.Configuration;
using RevitMcpLite.Utils;
using TripleZeroLabs.Os2;

namespace RevitMcpLite.Views
{
    /// <summary>
    /// Shown after the MCP server is turned on or off from the ribbon.
    /// When on, it shows which Claude apps are connected (with a button to connect the rest),
    /// the add-in's address (with a copy button) and what to do next.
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
                if (ClaudeClients.ServerInstalled)
                    Loaded += async (sender, e) => await ShowClaude(ClaudeClients.GetStatusAsync());
                else
                    ClaudeSection.Visibility = Visibility.Collapsed;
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

        private async void OnConnectClaude(object sender, RoutedEventArgs e)
        {
            ConnectButton.IsEnabled = false;
            await ShowClaude(ClaudeClients.ConnectAsync());
            ConnectButton.IsEnabled = true;
        }

        /// <summary>
        /// Lists the Claude apps found, one line each, and offers Connect Claude when one of them
        /// does not have the server in its settings yet.
        /// </summary>
        private async Task ShowClaude(Task<List<ClaudeClient>> query)
        {
            List<ClaudeClient> clients;
            try { clients = await query; }
            catch (Exception) { clients = null; }

            ClaudeList.Children.Clear();
            ConnectButton.Visibility = Visibility.Collapsed;

            if (clients == null)
            {
                ClaudeHint.Text = "Could not check Claude's settings. See Connect to Claude in the Start menu to connect by hand.";
                return;
            }
            if (clients.Count == 0)
            {
                ClaudeHint.Text = "Claude Desktop and Claude Code were not found for this Windows user. After installing one and opening it once, come back here and click Connect Claude.";
                ConnectButton.Visibility = Visibility.Visible;
                return;
            }

            foreach (ClaudeClient client in clients)
            {
                var dot = new Ellipse { Width = 8, Height = 8, Margin = new Thickness(2, 6, 8, 0), VerticalAlignment = VerticalAlignment.Top };
                if (client.IsConnected)
                    dot.SetResourceReference(Shape.FillProperty, "OS2.Brush.Success");
                else if (client.State == "unreadable")
                    dot.SetResourceReference(Shape.FillProperty, Os2ResourceKey.Brush.Danger);
                else
                    dot.SetResourceReference(Shape.FillProperty, "OS2.Brush.Border");

                var row = new DockPanel { Margin = new Thickness(0, 0, 0, 4) };
                DockPanel.SetDock(dot, Dock.Left);
                row.Children.Add(dot);
                row.Children.Add(new TextBlock { Text = $"{client.Label}: {client.Message}", TextWrapping = TextWrapping.Wrap });
                ClaudeList.Children.Add(row);
            }

            bool todo = clients.Any(client => client.State == "not-connected");
            ConnectButton.Visibility = todo ? Visibility.Visible : Visibility.Collapsed;
            ClaudeHint.Text = todo
                ? "Connect Claude adds the Revit MCP Lite server to the settings of each Claude listed as not connected."
                : "Claude starts the Revit MCP Lite server by itself; there is nothing to set up in Claude.";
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
