using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.IO.Pipes;
using System.Text;
using System.Security.Principal;
using System.Threading;
using System.Threading.Tasks;
using System.Web.Script.Serialization;

internal static class DiscordPresence
{
    private static readonly JavaScriptSerializer Json = new JavaScriptSerializer();
    private const int FrameLimit = 64 * 1024;

    private sealed class Frame
    {
        public int Opcode;
        public byte[] Body;
    }

    private static void Main(string[] args)
    {
        int gamePid;
        ulong application;
        if (args.Length != 3 || !int.TryParse(args[0], out gamePid) ||
            !ulong.TryParse(args[1], out application) || application == 0)
            return;

        string activityPath = args[2];
        string statusPath = activityPath + ".status";
        try
        {
            using (Process game = Process.GetProcessById(gamePid))
            {
                Func<bool> enabled = () => !game.HasExited && File.Exists(activityPath);
                while (enabled())
                {
                    WriteStatus(statusPath, "waiting");
                    for (int index = 0; index < 10 && enabled(); index++)
                    {
                        using (var pipe = new NamedPipeClientStream(".", "discord-ipc-" + index, PipeDirection.InOut, PipeOptions.Asynchronous, TokenImpersonationLevel.Identification))
                        {
                            try
                            {
                                pipe.Connect(65);
                                RunSession(pipe, gamePid, args[1], activityPath, statusPath, enabled);
                            }
                            catch (TimeoutException) { }
                            catch (IOException) { }
                            catch (UnauthorizedAccessException) { }
                            catch (AggregateException) { }
                        }
                    }
                    for (int wait = 0; wait < 20 && enabled(); wait++)
                        Thread.Sleep(150);
                }
            }
        }
        catch (ArgumentException) { }
        catch (InvalidOperationException) { }
        finally
        {
            try { File.Delete(statusPath); }
            catch (IOException) { }
            catch (UnauthorizedAccessException) { }
        }
    }

    internal static void RunSession(Stream pipe, int gamePid, string appId, string activityPath,
        string statusPath, Func<bool> enabled)
    {
        Send(pipe, 0, new { v = 1, client_id = appId });
        Stopwatch clock = Stopwatch.StartNew();
        bool ready = false;
        string sent = null;
        string nonce = null;
        long lastUpdate = -15000;
        Task<Frame> next = ReadAsync(pipe);
        try
        {
            while (enabled())
            {
                if (next.Wait(150))
                {
                    Frame frame = next.Result;
                    if (frame.Opcode == 2)
                    {
                        WriteStatus(statusPath, "rejected");
                        return;
                    }
                    if (frame.Opcode == 3)
                        WriteFrame(pipe, 4, frame.Body);
                    else if (frame.Opcode == 1)
                    {
                        var response = Json.Deserialize<Dictionary<string, object>>(Encoding.UTF8.GetString(frame.Body));
                        object evt;
                        object answer;
                        response.TryGetValue("evt", out evt);
                        response.TryGetValue("nonce", out answer);
                        if (Equals(evt, "READY"))
                            ready = true;
                        else if (nonce != null && Equals(nonce, answer))
                            WriteStatus(statusPath, Equals(evt, "ERROR") ? "rejected" : "connected");
                    }
                    next = ReadAsync(pipe);
                }
                if (!ready && clock.ElapsedMilliseconds > 5000)
                    return;
                if (!ready || clock.ElapsedMilliseconds - lastUpdate < 15000)
                    continue;

                try
                {
                    var file = new FileInfo(activityPath);
                    if (!file.Exists || file.Length > 4096)
                        continue;
                    string payload;
                    using (var stream = new FileStream(activityPath, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete))
                    using (var reader = new StreamReader(stream, Encoding.UTF8))
                        payload = reader.ReadToEnd();
                    if (payload == sent)
                        continue;
                    var activity = Json.Deserialize<Dictionary<string, object>>(payload);
                    if (activity == null || !activity.ContainsKey("details") || !activity.ContainsKey("state"))
                        continue;
                    nonce = Guid.NewGuid().ToString("N");
                    Send(pipe, 1, new { cmd = "SET_ACTIVITY", args = new { pid = gamePid, activity }, nonce });
                    sent = payload;
                    lastUpdate = clock.ElapsedMilliseconds;
                }
                catch (ArgumentException) { }
                catch (InvalidOperationException) { }
                catch (IOException) { }
            }
        }
        finally
        {
            if (ready && !enabled())
            {
                try
                {
                    Send(pipe, 1, new { cmd = "SET_ACTIVITY", args = new { pid = gamePid, activity = (object)null }, nonce = Guid.NewGuid().ToString("N") });
                }
                catch (IOException) { }
                catch (ObjectDisposedException) { }
            }
        }
    }

    private static Task<Frame> ReadAsync(Stream pipe)
    {
        return Task.Factory.StartNew(() =>
        {
            byte[] header = ReadExactly(pipe, 8);
            int length = BitConverter.ToInt32(header, 4);
            if (length < 0 || length > FrameLimit)
                throw new IOException("Invalid Discord frame size.");
            return new Frame { Opcode = BitConverter.ToInt32(header, 0), Body = ReadExactly(pipe, length) };
        }, CancellationToken.None, TaskCreationOptions.LongRunning, TaskScheduler.Default);
    }

    private static byte[] ReadExactly(Stream pipe, int length)
    {
        byte[] bytes = new byte[length];
        for (int offset = 0; offset < length;)
        {
            int read = pipe.Read(bytes, offset, length - offset);
            if (read == 0)
                throw new EndOfStreamException();
            offset += read;
        }
        return bytes;
    }

    private static void Send(Stream pipe, int opcode, object value)
    {
        WriteFrame(pipe, opcode, Encoding.UTF8.GetBytes(Json.Serialize(value)));
    }

    private static void WriteFrame(Stream pipe, int opcode, byte[] payload)
    {
        byte[] buffer = new byte[8 + payload.Length];
        Buffer.BlockCopy(BitConverter.GetBytes(opcode), 0, buffer, 0, 4);
        Buffer.BlockCopy(BitConverter.GetBytes(payload.Length), 0, buffer, 4, 4);
        Buffer.BlockCopy(payload, 0, buffer, 8, payload.Length);
        pipe.Write(buffer, 0, buffer.Length);
        pipe.Flush();
    }

    private static void WriteStatus(string path, string value)
    {
        try { File.WriteAllText(path, value); }
        catch (IOException) { }
        catch (UnauthorizedAccessException) { }
    }
}
