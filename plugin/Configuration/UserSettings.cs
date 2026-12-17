using System;
using System.IO;
using Newtonsoft.Json;
using RevitMcpLite.Helpers;

namespace RevitMcpLite.Configuration
{
    /// <summary>
    /// Per-user add-in settings, shared by every Revit version.
    /// Stored in %LocalAppData%\RevitMcpLite\addin-settings.json, outside the add-in folder,
    /// so reinstalling or upgrading the add-in keeps them.
    /// </summary>
    public class UserSettings
    {
        /// <summary>Start the MCP listener when Revit opens.</summary>
        [JsonProperty("autoStart")]
        public bool AutoStart { get; set; } = true;

        public static string FilePath => Path.Combine(
            Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
            "RevitMcpLite",
            "addin-settings.json");

        /// <summary>Loads the settings, or the defaults if the file is missing or unreadable.</summary>
        public static UserSettings Load()
        {
            try
            {
                if (File.Exists(FilePath))
                {
                    return JsonConvert.DeserializeObject<UserSettings>(File.ReadAllText(FilePath)) ?? new UserSettings();
                }
            }
            catch (Exception ex)
            {
                McpLogger.Error("UserSettings", $"Could not read {FilePath}; using defaults", ex);
            }
            return new UserSettings();
        }

        public void Save()
        {
            try
            {
                Directory.CreateDirectory(Path.GetDirectoryName(FilePath));
                File.WriteAllText(FilePath, JsonConvert.SerializeObject(this, Formatting.Indented));
            }
            catch (Exception ex)
            {
                McpLogger.Error("UserSettings", $"Could not write {FilePath}", ex);
            }
        }
    }
}
