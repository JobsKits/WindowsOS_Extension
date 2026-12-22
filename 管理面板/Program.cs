// JobsExplorerManager | 资源管理器扩展管理
// Created by Jobs on 2026年12月21日，星期一.

using System;
using System.IO;
using System.Management.Automation;
using System.Management.Automation.Runspaces;
using System.Runtime.CompilerServices;
using System.Threading;
using System.Windows.Forms;

namespace Jobs.ExplorerManager
{
    internal static class Program
    {
        private const string Title = "Jobs 资源管理器扩展管理";

        [STAThread]
        private static int Main(string[] args)
        {
            try
            {
                bool preview = args.Length == 1 &&
                    string.Equals(args[0], "-Preview", StringComparison.OrdinalIgnoreCase);
                if (args.Length != 0 && !preview)
                    throw new ArgumentException("支持的启动参数为 -Preview（仅预览）。");

                RunPanel(AppDomain.CurrentDomain.BaseDirectory, preview);
                return 0;
            }
            catch (Exception error)
            {
                MessageBox.Show(error.Message, Title, MessageBoxButtons.OK, MessageBoxIcon.Error);
                return 1;
            }
        }

        private static string RequireFile(string root, string relativePath)
        {
            string path = Path.GetFullPath(Path.Combine(root, relativePath));
            if (!File.Exists(path))
                throw new FileNotFoundException("缺少面板文件，请完整解压 Windows 扩展包。\n" + path);
            return path;
        }

        // 延迟加载系统 PowerShell，确保缺少组件时仍可用上面的原生对话框报告。
        [MethodImpl(MethodImplOptions.NoInlining)]
        private static void RunPanel(string root, bool preview)
        {
            RequireFile(root, "../Extensions.json");
            RequireFile(root, "Scripts/Catalog.psm1");
            RequireFile(root, "Scripts/Installer.psm1");
            RequireFile(root, "Scripts/SelectionPanel.psm1");
            RequireFile(root, "Scripts/ManagerPanelTranslations.json");
            RequireFile(root, "Scripts/ManagementWorker.ps1/ManagementWorker.ps1");
            string script = RequireFile(root, "Scripts/Manage.ps1/Manage.ps1");

            // 事件处理器与 Application.Run 共用 GUI 主线程和同一个运行空间。
            using (var space = RunspaceFactory.CreateRunspace(InitialSessionState.CreateDefault()))
            {
                space.ApartmentState = ApartmentState.STA;
                space.ThreadOptions = PSThreadOptions.UseCurrentThread;
                space.Open();
                var previous = Runspace.DefaultRunspace;
                string previousPolicy = Environment.GetEnvironmentVariable("PSExecutionPolicyPreference");
                try
                {
                    Runspace.DefaultRunspace = space;
                    using (var panel = PowerShell.Create())
                    {
                        panel.Runspace = space;
                        ConfigureLocalScripts(panel);
                        panel.AddCommand(script).AddParameter("GuiHost").AddParameter("Preview", preview);
                        panel.Invoke();
                        if (panel.Streams.Error.Count != 0)
                            throw new InvalidOperationException(panel.Streams.Error[0].ToString());
                    }
                }
                catch (RuntimeException error) when (error is PSSecurityException ||
                    error.ErrorRecord?.CategoryInfo.Category == ErrorCategory.SecurityError ||
                    error.ErrorRecord?.CategoryInfo.Category == ErrorCategory.PermissionDenied)
                {
                    throw new InvalidOperationException(
                        "系统拒绝加载面板。请核实下载来源、文件的 Internet 标记及组织脚本策略。\n\n" +
                        error.Message, error);
                }
                finally
                {
                    Runspace.DefaultRunspace = previous;
                    if (Environment.OSVersion.Platform == PlatformID.Win32NT)
                        Environment.SetEnvironmentVariable("PSExecutionPolicyPreference", previousPolicy,
                            EnvironmentVariableTarget.Process);
                }
            }
        }

        // 仅在 Windows 各作用域都没有显式策略时，允许本进程执行本地脚本。
        // 不写入用户或计算机配置，也不自动移除下载标记。
        private static void ConfigureLocalScripts(PowerShell panel)
        {
            if (Environment.OSVersion.Platform != PlatformID.Win32NT)
                return;

            var policies = panel.AddCommand("Get-ExecutionPolicy").AddParameter("List").Invoke();
            panel.Commands.Clear();
            if (panel.HadErrors || policies.Count == 0)
                return;
            foreach (var scope in policies)
            {
                if (scope.Properties["ExecutionPolicy"]?.Value?.ToString() != "Undefined")
                    return;
            }
            Environment.SetEnvironmentVariable("PSExecutionPolicyPreference", "RemoteSigned",
                EnvironmentVariableTarget.Process);
        }
    }
}
