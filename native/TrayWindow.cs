using System;
using System.Globalization;
using System.IO;
using System.Runtime.InteropServices;
using System.Threading;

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

    [StructLayout(LayoutKind.Sequential)]
    private struct Rect { public int Left, Top, Right, Bottom; }

    [DllImport("user32.dll")]
    private static extern bool GetWindowRect(IntPtr window, out Rect rect);

    [DllImport("user32.dll")]
    private static extern IntPtr GetWindow(IntPtr window, uint direction);

    [DllImport("dwmapi.dll", EntryPoint = "DwmGetWindowAttribute")]
    private static extern int GetFrameBounds(IntPtr window, uint attribute, out Rect rect, int size);

    [DllImport("dwmapi.dll", EntryPoint = "DwmGetWindowAttribute")]
    private static extern int GetCloaked(IntPtr window, uint attribute, out int cloaked, int size);

    [DllImport("gdi32.dll")]
    private static extern IntPtr CreateRectRgn(int left, int top, int right, int bottom);

    [DllImport("gdi32.dll")]
    private static extern int CombineRgn(IntPtr destination, IntPtr left, IntPtr right, int mode);

    [DllImport("gdi32.dll")]
    private static extern bool DeleteObject(IntPtr handle);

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

    [DllImport("user32.dll")]
    private static extern bool SetLayeredWindowAttributes(IntPtr window, uint key, byte opacity, uint flags);

    // HTTRANSPARENT alone only routes clicks within one UI thread.
    private static void PassClicks(IntPtr window, bool enabled)
    {
        const int flags = 0x80000 | 0x20;
        int style = GetWindowLong(window, ExtendedStyle);
        SetWindowLong(window, ExtendedStyle, enabled ? style | flags : style & ~flags);
        if (enabled) SetLayeredWindowAttributes(window, 0, 255, 2);
    }

    private static int InputLoop(IntPtr window, uint process)
    {
        string line;
        uint owner;
        while ((line = Console.ReadLine()) != null && GetWindowThreadProcessId(window, out owner) != 0 && owner == process)
        {
            if (line == "pass" || line == "block")
                PassClicks(window, line == "pass");
            else
            {
                long handle;
                if (!long.TryParse(line, out handle)) continue;
                var fx = new IntPtr(handle);
                if (fx != window && GetWindowThreadProcessId(fx, out owner) != 0 && owner == process)
                    PassClicks(fx, true);
            }
        }
        if (GetWindowThreadProcessId(window, out owner) != 0 && owner == process) PassClicks(window, false);
        return 0;
    }

    public static int Main(string[] args)
    {
        long handle;
        uint expectedProcess;
        if (args.Length < 3 || args.Length > 4 ||
            !long.TryParse(args[1], NumberStyles.Integer, CultureInfo.InvariantCulture, out handle) ||
            !uint.TryParse(args[2], NumberStyles.Integer, CultureInfo.InvariantCulture, out expectedProcess))
            return 2;

        var window = new IntPtr(handle);
        uint owner;
        if (!IsWindow(window) || GetWindowThreadProcessId(window, out owner) == 0 ||
            owner != expectedProcess || GetAncestor(window, 2) != window)
            return 3;

        if (args[0] == "input") return InputLoop(window, expectedProcess);
        if (args[0] == "observe" && args.Length == 4)
            return Observe(window, expectedProcess, args[3]);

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

    private static int Observe(IntPtr window, uint process, string path)
    {
        string previous = "";
        uint owner;
        try
        {
            while (GetWindowThreadProcessId(window, out owner) != 0 && owner == process)
            {
                string state = IsCovered(window) ? "covered" : "visible";
                if (state != previous)
                {
                    File.WriteAllText(path, state);
                    previous = state;
                }
                Thread.Sleep(400);
            }
        }
        catch (IOException) { return 8; }
        finally { try { File.Delete(path); } catch (IOException) {} }
        return 0;
    }

    private static bool IsCovered(IntPtr window)
    {
        if (!IsWindowVisible(window) || IsIconic(window)) return true;
        Rect game;
        if (GetFrameBounds(window, 9, out game, 16) != 0 && !GetWindowRect(window, out game)) return false;
        IntPtr remaining = CreateRectRgn(game.Left, game.Top, game.Right, game.Bottom);
        if (remaining == IntPtr.Zero) return false;
        try
        {
            // Only subtract visible, opaque windows above the game in the Z order.
            IntPtr upper = window;
            for (int i = 0; i < 256; i++)
            {
                upper = GetWindow(upper, 3);
                if (upper == IntPtr.Zero) break;
                if (!IsWindowVisible(upper) || IsIconic(upper) ||
                    (GetWindowLong(upper, ExtendedStyle) & (0x00080000 | 0x20 | 0x00200000)) != 0)
                    continue;
                int cloaked;
                if (GetCloaked(upper, 14, out cloaked, 4) != 0 || cloaked != 0) continue;
                Rect bounds;
                if (GetFrameBounds(upper, 9, out bounds, 16) != 0) continue;
                // Inset the frame so rounded corners cannot hide a visible sliver.
                const int inset = 10;
                if (bounds.Right-bounds.Left <= 2*inset || bounds.Bottom-bounds.Top <= 2*inset) continue;
                IntPtr cover = CreateRectRgn(bounds.Left+inset, bounds.Top+inset, bounds.Right-inset, bounds.Bottom-inset);
                if (cover == IntPtr.Zero) continue;
                int remainingType = CombineRgn(remaining, remaining, cover, 4);
                DeleteObject(cover);
                if (remainingType == 1) return true;
                if (remainingType == 0) return false;
            }
            return false;
        }
        finally { DeleteObject(remaining); }
    }
}
