using System;
using System.Globalization;
using System.Runtime.InteropServices;

internal static class TrayWindow
{
    private const int ExtendedStyle = -20;
    private const int ToolWindow = 0x00000080;
    private const int AppWindow = 0x00040000;
    private const int Hide = 0;
    private const int ShowWithoutActivation = 4;
    private const int Show = 5;
    private const int Restore = 9;
    private const uint FrameOnly = 0x0020 | 0x0010 | 0x0004 | 0x0002 | 0x0001;

    [DllImport("user32.dll")]
    private static extern bool IsWindow(IntPtr window);

    [DllImport("user32.dll")]
    private static extern bool IsWindowVisible(IntPtr window);

    [DllImport("user32.dll")]
    private static extern bool IsIconic(IntPtr window);

    [DllImport("user32.dll")]
    private static extern uint GetWindowThreadProcessId(IntPtr window, out uint process);

    [DllImport("user32.dll")]
    private static extern IntPtr GetAncestor(IntPtr window, uint flags);

    [DllImport("user32.dll", EntryPoint = "GetWindowLongW", SetLastError = true)]
    private static extern int GetWindowLong(IntPtr window, int index);

    [DllImport("user32.dll", EntryPoint = "SetWindowLongW", SetLastError = true)]
    private static extern int SetWindowLong(IntPtr window, int index, int value);

    [DllImport("user32.dll")]
    private static extern bool ShowWindow(IntPtr window, int state);

    [DllImport("user32.dll")]
    private static extern bool ShowWindowAsync(IntPtr window, int state);

    [DllImport("user32.dll")]
    private static extern bool SetWindowPos(IntPtr window, IntPtr after, int x, int y, int width, int height, uint flags);

    public static int Main(string[] args)
    {
        long handle;
        uint expectedProcess;
        if (args.Length != 3 ||
            !long.TryParse(args[1], NumberStyles.Integer, CultureInfo.InvariantCulture, out handle) ||
            !uint.TryParse(args[2], NumberStyles.Integer, CultureInfo.InvariantCulture, out expectedProcess))
            return 2;

        var window = new IntPtr(handle);
        uint owner;
        if (!IsWindow(window) || GetWindowThreadProcessId(window, out owner) == 0 ||
            owner != expectedProcess || GetAncestor(window, 2) != window)
            return 3;

        int style = GetWindowLong(window, ExtendedStyle);
        int trayStyle = (style & ~AppWindow) | ToolWindow;
        switch (args[0])
        {
            case "check": return style == trayStyle ? 0 : 4;
            case "hidden": return !IsWindowVisible(window) && !IsIconic(window) ? 0 : 6;
            case "visible": return IsWindowVisible(window) && !IsIconic(window) ? 0 : 6;
            case "hide": return ShowWindowAsync(window, Hide) ? 0 : 7;
            case "show": return ShowWindowAsync(window, IsIconic(window) ? Restore : Show) ? 0 : 7;
            case "apply": break;
            default: return 2;
        }
        if (style == trayStyle)
            return 0;

        bool visible = IsWindowVisible(window);
        bool minimized = IsIconic(window);
        // Explorer evaluates taskbar eligibility again when a hidden window is shown.
        if (visible)
            ShowWindow(window, Hide);
        SetWindowLong(window, ExtendedStyle, trayStyle);
        SetWindowPos(window, IntPtr.Zero, 0, 0, 0, 0, FrameOnly);
        if (visible && !minimized)
            ShowWindow(window, ShowWithoutActivation);
        int actual = GetWindowLong(window, ExtendedStyle);
        return (actual & (AppWindow | ToolWindow)) == ToolWindow ? 0 : 5;
    }
}
