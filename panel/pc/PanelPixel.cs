// Panel de la PC para el Pixel. Lee MSI Afterburner, maneja volumen y microfono y abre programas.
// Sin dependencias: se compila con el compilador que trae Windows (compilar.ps1), que solo entiende C# 5.
// Debe correr SIN administrador: lo que abra heredaria esos permisos.
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Imaging;
using System.IO;
using System.IO.MemoryMappedFiles;
using System.Linq;
using System.Net;
using System.Net.NetworkInformation;
using System.Net.Sockets;
using System.Runtime.InteropServices;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading;
using System.Web.Script.Serialization;
using System.Windows.Forms;

static class Programa
{
    static readonly string Carpeta = AppDomain.CurrentDomain.BaseDirectory;

    [STAThread]
    static void Main()
    {
        bool nuevo;
        using (new Mutex(true, "Local\\PanelPixel", out nuevo))
        {
            if (!nuevo) return;
            try { Servidor.Iniciar(Carpeta); }
            catch (Exception e) { Registro.Anotar("No pudo iniciar: " + e.Message); return; }

            using (var icono = new NotifyIcon())
            {
                var menu = new ContextMenuStrip();
                menu.Items.Add("Salir del panel", null, delegate { icono.Visible = false; Application.Exit(); });
                icono.Icon = SystemIcons.Application;
                icono.Text = "Panel del Pixel";
                icono.ContextMenuStrip = menu;
                icono.Visible = true;
                Application.Run();
            }
        }
    }
}

static class Registro
{
    static readonly object Candado = new object();
    static readonly string Archivo = Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "panel.log");
    public static void Anotar(string texto)
    {
        lock (Candado)
        {
            try
            {
                var f = new FileInfo(Archivo);
                if (f.Exists && f.Length > 500000) f.Delete();
                File.AppendAllText(Archivo, DateTime.Now.ToString("yyyy-MM-dd HH:mm:ss ") + texto + "\r\n");
            }
            catch { }
        }
    }
}

static class Servidor
{
    const int Puerto = 8770;
    static string carpeta;
    static byte[] clave;
    static readonly HashSet<string> permitidas = new HashSet<string> { "127.0.0.1" };

    public static void Iniciar(string ruta)
    {
        carpeta = ruta;
        foreach (var l in File.ReadAllLines(Path.Combine(ruta, "permitidas.txt")))
        {
            IPAddress ip;
            if (IPAddress.TryParse(l.Trim(), out ip)) permitidas.Add(ip.ToString());
        }
        clave = Encoding.ASCII.GetBytes(LeerClave(Path.Combine(ruta, "clave.txt")));
        Programas.Iniciar(Path.Combine(ruta, "programas.txt"));
        Sensores.Iniciar();

        var oyente = new TcpListener(IPAddress.Any, Puerto);
        oyente.Server.ExclusiveAddressUse = true;
        oyente.Start(20);
        var hilo = new Thread(delegate()
        {
            while (true)
            {
                try
                {
                    var c = oyente.AcceptTcpClient();
                    ThreadPool.QueueUserWorkItem(delegate { Atender(c); });
                }
                catch (Exception e) { Registro.Anotar("Conexion: " + e.Message); Thread.Sleep(500); }
            }
        });
        hilo.IsBackground = true;
        hilo.Start();
        Registro.Anotar("Panel iniciado");
    }

    static string LeerClave(string archivo)
    {
        if (File.Exists(archivo))
        {
            var t = File.ReadAllText(archivo).Trim();
            if (t.Length >= 32) return t;
        }
        var b = new byte[24];
        using (var r = RandomNumberGenerator.Create()) r.GetBytes(b);
        var nueva = BitConverter.ToString(b).Replace("-", "").ToLowerInvariant();
        File.WriteAllText(archivo, nueva);
        return nueva;
    }

    static bool ClaveCorrecta(string dada)
    {
        var d = Encoding.ASCII.GetBytes(dada ?? "");
        int dif = d.Length ^ clave.Length;
        for (int i = 0; i < clave.Length; i++) dif |= clave[i] ^ (i < d.Length ? d[i] : 0);
        return dif == 0;
    }

    static void Atender(TcpClient c)
    {
        using (c)
        {
            try
            {
                var ip = ((IPEndPoint)c.Client.RemoteEndPoint).Address.ToString();
                if (!permitidas.Contains(ip)) return;
                c.ReceiveTimeout = 3000; c.SendTimeout = 5000; c.NoDelay = true;
                var flujo = c.GetStream();

                var cab = new List<byte>(1024);
                while (true)
                {
                    int b = flujo.ReadByte();
                    if (b < 0) return;
                    cab.Add((byte)b);
                    int n = cab.Count;
                    if (n >= 4 && cab[n - 1] == 10 && cab[n - 2] == 13 && cab[n - 3] == 10) break;
                    if (n > 16384) return;
                }
                var lineas = Encoding.ASCII.GetString(cab.ToArray()).Split(new[] { "\r\n" }, StringSplitOptions.None);
                var p = lineas[0].Split(' ');
                if (p.Length < 2) return;
                string dada = null;
                foreach (var l in lineas)
                    if (l.StartsWith("X-Clave:", StringComparison.OrdinalIgnoreCase)) dada = l.Substring(8).Trim();

                var partes = p[1].Split(new[] { '?' }, 2);
                Responder(flujo, p[0], partes[0], Consulta(partes.Length > 1 ? partes[1] : ""), dada);
            }
            catch (IOException) { }
            catch (Exception e) { Registro.Anotar("Pedido: " + e.GetType().Name + " " + e.Message); }
        }
    }

    static Dictionary<string, string> Consulta(string q)
    {
        var d = new Dictionary<string, string>();
        foreach (var par in q.Split('&'))
        {
            var kv = par.Split(new[] { '=' }, 2);
            if (kv.Length == 2) d[kv[0]] = Uri.UnescapeDataString(kv[1]);
        }
        return d;
    }

    static int Numero(Dictionary<string, string> q, string k, int min, int max)
    {
        int v; string s;
        if (!q.TryGetValue(k, out s) || !int.TryParse(s, out v) || v < min || v > max) throw new ArgumentException("valor de " + k);
        return v;
    }

    static void Responder(Stream s, string metodo, string ruta, Dictionary<string, string> q, string dada)
    {
        if (metodo == "GET" && ruta == "/") { Enviar(s, "200 OK", "text/html; charset=utf-8", File.ReadAllBytes(Path.Combine(carpeta, "panel.html"))); return; }
        if (metodo == "GET" && ruta == "/vivo") { Texto(s, "200 OK", "ok"); return; }
        if (!ruta.StartsWith("/api/")) { Texto(s, "404 Not Found", "no existe"); return; }
        if (!ClaveCorrecta(dada)) { Texto(s, "403 Forbidden", "clave"); return; }

        try
        {
            switch (metodo + " " + ruta)
            {
                case "GET /api/estado": Json(s, Estado()); return;
                case "GET /api/apps": Json(s, Programas.Lista().Select(a => new { id = a.Id, nombre = a.Nombre }).ToArray()); return;
                case "GET /api/icono":
                    var png = Programas.Icono(Numero(q, "i", 0, Programas.Espacios - 1));
                    if (png == null) Texto(s, "404 Not Found", "sin icono"); else Enviar(s, "200 OK", "image/png", png);
                    return;
                case "POST /api/volumen": Audio.PonerVolumen(Numero(q, "v", 0, 100)); break;
                case "POST /api/mudo": Audio.PonerMudo(Numero(q, "m", 0, 1) == 1); break;
                case "POST /api/micro": Audio.PonerMicro(Numero(q, "m", 0, 1) == 1); break;
                case "POST /api/abrir": Programas.Abrir(Numero(q, "i", 0, Programas.Espacios - 1)); break;
                case "POST /api/programa": Programas.Cambiar(Numero(q, "i", 0, Programas.Espacios - 1), q.ContainsKey("id") ? q["id"] : ""); break;
                default: Texto(s, "404 Not Found", "no existe"); return;
            }
            Json(s, Estado());
        }
        catch (ArgumentException e) { Texto(s, "400 Bad Request", e.Message); }
        catch (Exception e)
        {
            Registro.Anotar(ruta + ": " + e.GetType().Name + " " + e.Message);
            Texto(s, "500 Internal Server Error", "error");
        }
    }

    static object Estado()
    {
        var d = Sensores.Leer();
        int vol; bool mudo; bool? micro;
        Audio.Leer(out vol, out mudo, out micro);
        d["vol"] = vol; d["mudo"] = mudo; d["micro"] = micro;
        d["programas"] = Programas.Elegidos();
        return d;
    }

    static void Json(Stream s, object o) { Enviar(s, "200 OK", "application/json; charset=utf-8", Encoding.UTF8.GetBytes(new JavaScriptSerializer().Serialize(o))); }
    static void Texto(Stream s, string estado, string t) { Enviar(s, estado, "text/plain; charset=utf-8", Encoding.UTF8.GetBytes(t)); }
    static void Enviar(Stream s, string estado, string tipo, byte[] cuerpo)
    {
        var cab = Encoding.ASCII.GetBytes("HTTP/1.1 " + estado + "\r\nContent-Type: " + tipo + "\r\nContent-Length: " + cuerpo.Length +
            "\r\nCache-Control: no-store\r\nX-Content-Type-Options: nosniff\r\nX-Frame-Options: DENY\r\nConnection: close\r\n\r\n");
        s.Write(cab, 0, cab.Length); s.Write(cuerpo, 0, cuerpo.Length); s.Flush();
    }
}

static class Sensores
{
    [StructLayout(LayoutKind.Sequential)]
    class EstadoMemoria
    {
        public uint largo = 64; public uint carga;
        public ulong total, libre, totalPag, librePag, totalVirt, libreVirt, extra;
    }
    [DllImport("kernel32.dll")] static extern bool GlobalMemoryStatusEx([In, Out] EstadoMemoria m);

    static string cpu = "", gpu = "";
    static double videoTotal;
    static double baja, sube, enlace;

    public static void Iniciar()
    {
        using (var k = Microsoft.Win32.Registry.LocalMachine.OpenSubKey(@"HARDWARE\DESCRIPTION\System\CentralProcessor\0"))
        {
            var n = k == null ? "" : "" + k.GetValue("ProcessorNameString");
            var m = Regex.Match(n, @"(i\d-\w+|Ultra \d \w+|Ryzen.*?\d{4}\w*)");
            cpu = m.Success ? m.Value : n.Trim();
        }
        var h = new Thread(Vigilar); h.IsBackground = true; h.Start();
    }

    static void LeerGrafica()
    {
        try
        {
            var i = new ProcessStartInfo("nvidia-smi", "--query-gpu=name,memory.total --format=csv,noheader,nounits");
            i.UseShellExecute = false; i.CreateNoWindow = true; i.RedirectStandardOutput = true;
            using (var p = Process.Start(i))
            {
                var t = p.StandardOutput.ReadLine() ?? ""; p.WaitForExit(5000);
                var c = t.Split(',');
                gpu = c[0].Replace("NVIDIA", "").Replace("GeForce", "").Replace("Laptop GPU", "").Trim();
                videoTotal = double.Parse(c[1].Trim(), System.Globalization.CultureInfo.InvariantCulture) / 1024;
            }
        }
        catch (Exception e) { Registro.Anotar("nvidia-smi: " + e.Message); }
    }

    static NetworkInterface Red()
    {
        return NetworkInterface.GetAllNetworkInterfaces().FirstOrDefault(n => n.OperationalStatus == OperationalStatus.Up
            && n.NetworkInterfaceType != NetworkInterfaceType.Loopback && n.NetworkInterfaceType != NetworkInterfaceType.Tunnel
            && n.GetIPProperties().GatewayAddresses.Any(g => g.Address.AddressFamily == AddressFamily.InterNetwork && !g.Address.Equals(IPAddress.Any)));
    }

    static void Vigilar()
    {
        LeerGrafica();
        string antes = null; long r0 = 0, t0 = 0; var reloj = Stopwatch.StartNew(); double s0 = 0;
        while (true)
        {
            try
            {
                var n = Red();
                if (n == null) { antes = null; baja = sube = 0; }
                else
                {
                    var e = n.GetIPv4Statistics(); double s = reloj.Elapsed.TotalSeconds;
                    if (n.Id == antes && s > s0)
                    {
                        baja = Math.Max(0, e.BytesReceived - r0) / (s - s0) / 1e6;
                        sube = Math.Max(0, e.BytesSent - t0) / (s - s0) / 1e6;
                    }
                    antes = n.Id; r0 = e.BytesReceived; t0 = e.BytesSent; s0 = s; enlace = n.Speed / 8e6;
                }
            }
            catch (Exception e) { Registro.Anotar("Red: " + e.Message); Thread.Sleep(10000); }
            Thread.Sleep(1000);
        }
    }

    // Memoria compartida de MSI Afterburner. Devuelve null si esta cerrado o dejo de actualizar.
    static Dictionary<string, float> Afterburner()
    {
        try
        {
            using (var m = MemoryMappedFile.OpenExisting("MAHMSharedMemory", MemoryMappedFileRights.Read))
            using (var v = m.CreateViewAccessor(0, 0, MemoryMappedFileAccess.Read))
            {
                if (v.ReadUInt32(0) != 0x4D41484D) return null;
                uint cab = v.ReadUInt32(8), n = v.ReadUInt32(12), largo = v.ReadUInt32(16);
                double edad = (DateTime.UtcNow - new DateTime(1970, 1, 1)).TotalSeconds - v.ReadUInt32(20);
                if (edad > 15 || n > 1000) return null;
                var d = new Dictionary<string, float>(StringComparer.OrdinalIgnoreCase); var b = new byte[260];
                for (uint i = 0; i < n; i++)
                {
                    long o = cab + (long)i * largo;
                    v.ReadArray(o, b, 0, 260);
                    int f = Array.IndexOf(b, (byte)0);
                    float x = v.ReadSingle(o + 1300);
                    if (x < 1e30f) d[Encoding.Default.GetString(b, 0, f < 0 ? 260 : f)] = x;
                }
                return d;
            }
        }
        catch (FileNotFoundException) { return null; }
        catch (UnauthorizedAccessException) { return null; }
    }

    static object Dato(Dictionary<string, float> a, string k, double entre)
    {
        float x;
        return a != null && a.TryGetValue(k, out x) ? (object)Math.Round(x / entre, 2) : null;
    }

    // Con dos graficas, Afterburner antepone "GPU1"; con una sola puede usar "GPU" o nada.
    static object Grafica(Dictionary<string, float> a, string k, double entre)
    {
        return Dato(a, "GPU1 " + k, entre) ?? Dato(a, "GPU " + k, entre) ?? Dato(a, k, entre);
    }

    public static Dictionary<string, object> Leer()
    {
        var a = Afterburner();
        var m = new EstadoMemoria(); GlobalMemoryStatusEx(m);
        var c = new DriveInfo("C");
        const double G = 1073741824.0;
        return new Dictionary<string, object> {
            { "afterburner", a != null },
            { "cpu", new { nombre = cpu, t = Dato(a, "CPU temperature", 1), uso = Dato(a, "CPU usage", 1), w = Dato(a, "CPU power", 1), ghz = Dato(a, "CPU clock", 1000) } },
            { "gpu", new { nombre = gpu, t = Grafica(a, "temperature", 1), uso = Grafica(a, "usage", 1), w = Grafica(a, "power", 1), ghz = Grafica(a, "core clock", 1000) } },
            { "ram", new { usado = Math.Round((m.total - m.libre) / G, 2), total = Math.Round(m.total / G, 2) } },
            { "video", new { usado = Grafica(a, "memory usage", 1024), total = Math.Round(videoTotal, 2) } },
            { "disco", new { usado = Math.Round((c.TotalSize - c.TotalFreeSpace) / G), total = Math.Round(c.TotalSize / G) } },
            { "red", new { baja = Math.Round(baja, 2), sube = Math.Round(sube, 2), enlace = Math.Round(enlace) } }
        };
    }
}

static class Audio
{
    [ComImport, Guid("BCDE0395-E52F-467C-8E3D-C4579291692E")] class Enumerador { }
    [ComImport, Guid("A95664D2-9614-4F35-A746-DE8DB63617E6"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IEnumerador
    {
        [PreserveSig] int EnumAudioEndpoints(int flujo, int estado, out IColeccion c);
        [PreserveSig] int GetDefaultAudioEndpoint(int flujo, int papel, out IEquipo e);
    }
    [ComImport, Guid("0BD7A1BE-7A1A-44DB-8397-CC5392387B5E"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IColeccion { void GetCount(out int n); void Item(int i, out IEquipo e); }
    [ComImport, Guid("D666063F-1587-4E43-81F1-B948E807363F"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IEquipo { void Activate(ref Guid iid, int ctx, IntPtr p, [MarshalAs(UnmanagedType.IUnknown)] out object o); void _2(int m, out IntPtr p); void GetId([MarshalAs(UnmanagedType.LPWStr)] out string id); }
    [ComImport, Guid("5CDF2C82-841E-4546-9722-0CF74078229A"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IVolumen
    {
        void _1(IntPtr p); void _2(IntPtr p); void _3(out int n);
        void _4(float f, IntPtr g);
        void SetMasterVolumeLevelScalar(float f, IntPtr g);
        void _6(out float f);
        void GetMasterVolumeLevelScalar(out float f);
        void _8(int c, float f, IntPtr g); void _9(int c, float f, IntPtr g); void _10(int c, out float f); void _11(int c, out float f);
        void SetMute([MarshalAs(UnmanagedType.Bool)] bool m, IntPtr g);
        void GetMute([MarshalAs(UnmanagedType.Bool)] out bool m);
    }

    static IVolumen Abrir(IEquipo e)
    {
        var iid = typeof(IVolumen).GUID; object o;
        e.Activate(ref iid, 23, IntPtr.Zero, out o);
        return (IVolumen)o;
    }

    static IVolumen Salida()
    {
        IEquipo e;
        return ((IEnumerador)new Enumerador()).GetDefaultAudioEndpoint(0, 1, out e) == 0 ? Abrir(e) : null;
    }

    // Todos los microfonos activos: si un programa usa otro que no sea el predeterminado, tambien queda en silencio.
    class Micro { public string Id; public IVolumen V; }
    static List<Micro> Micros()
    {
        var r = new List<Micro>(); IColeccion c; int n;
        if (((IEnumerador)new Enumerador()).EnumAudioEndpoints(1, 1, out c) != 0) return r;
        c.GetCount(out n);
        for (int i = 0; i < n; i++) { IEquipo e; string id; c.Item(i, out e); e.GetId(out id); r.Add(new Micro { Id = id, V = Abrir(e) }); }
        return r;
    }

    public static void Leer(out int vol, out bool mudo, out bool? micro)
    {
        vol = -1; mudo = false; micro = null;
        try
        {
            var s = Salida();
            if (s != null) { float f; s.GetMasterVolumeLevelScalar(out f); vol = (int)Math.Round(f * 100); s.GetMute(out mudo); }
            var ms = Micros();
            if (ms.Count > 0) micro = ms.All(m => { bool b; m.V.GetMute(out b); return b; });
        }
        catch (COMException) { }
    }

    public static void PonerVolumen(int v)
    {
        var s = Salida(); if (s == null) return;
        s.SetMasterVolumeLevelScalar(v / 100f, IntPtr.Zero);
        if (v > 0) s.SetMute(false, IntPtr.Zero);
    }
    public static void PonerMudo(bool m) { var s = Salida(); if (s != null) s.SetMute(m, IntPtr.Zero); }

    // Los audifonos Bluetooth ponen su volumen en 0 al silenciarlos, y a veces no vuelve al que tenia: se guarda y se repone.
    static readonly Dictionary<string, float> volMicro = new Dictionary<string, float>();
    public static void PonerMicro(bool m)
    {
        lock (volMicro)
        {
            var ms = Micros();
            foreach (var x in ms)
            {
                bool mudo; float v;
                x.V.GetMute(out mudo); x.V.GetMasterVolumeLevelScalar(out v);
                // Un volumen casi en 0 con otro ya guardado es el fallo, no lo que eligio la persona: se conserva el guardado.
                if (m && !mudo && v > 0 && (v > 0.1f || !volMicro.ContainsKey(x.Id))) volMicro[x.Id] = v;
                x.V.SetMute(m, IntPtr.Zero);
            }
            if (m) return;
            for (int n = 0; n < 3; n++)   // el cambio de los audifonos puede llegar un momento despues
            {
                Thread.Sleep(150);
                foreach (var x in ms)
                {
                    float antes, v;
                    if (!volMicro.TryGetValue(x.Id, out antes)) continue;
                    x.V.GetMasterVolumeLevelScalar(out v);
                    if (Math.Abs(v - antes) > 0.04f) x.V.SetMasterVolumeLevelScalar(antes, IntPtr.Zero);
                }
            }
            volMicro.Clear();
        }
    }
}

class App { public string Id, Nombre; }

// Solo se puede abrir lo que Windows muestra en su lista de aplicaciones; nunca un comando escrito desde el telefono.
static class Programas
{
    public const int Espacios = 6;
    static string archivo;
    static readonly object candado = new object();
    static List<App> lista = new List<App>();
    static DateTime leida = DateTime.MinValue;
    static readonly string[] elegidos = new string[Espacios];
    static readonly Dictionary<string, byte[]> iconos = new Dictionary<string, byte[]>();

    public static void Iniciar(string ruta)
    {
        archivo = ruta;
        for (int i = 0; i < Espacios; i++) elegidos[i] = "";
        if (File.Exists(ruta))
        {
            var l = File.ReadAllLines(ruta);
            for (int i = 0; i < Espacios && i < l.Length; i++) elegidos[i] = l[i].Trim();
        }
        var h = new Thread(delegate()
        {
            // Al iniciar sesion, Windows puede tardar en contestar: se reintenta en vez de cerrar el programa.
            for (int n = 0; ; n++)
            {
                try { Lista(); break; }
                catch (Exception e) { Registro.Anotar("Lista de programas: " + e.Message); if (n == 9) return; Thread.Sleep(15000); }
            }
            if (File.Exists(archivo)) return;
            // Primera vez: algunos programas comunes, si estan instalados.
            var nombres = new[] { "Google Chrome", "WhatsApp", "Explorador de archivos|File Explorer", "VNC Viewer|RealVNC Viewer" };
            for (int i = 0; i < nombres.Length; i++)
            {
                var a = lista.FirstOrDefault(x => nombres[i].Split('|').Contains(x.Nombre));
                if (a != null) elegidos[i] = a.Id;
            }
            Guardar();
        });
        h.IsBackground = true; h.Start();
    }

    static void EnSTA(Action a)
    {
        Exception falla = null;
        var h = new Thread(delegate() { try { a(); } catch (Exception e) { falla = e; } });
        h.IsBackground = true; h.SetApartmentState(ApartmentState.STA); h.Start();
        if (!h.Join(20000)) throw new TimeoutException("Windows no respondio");
        if (falla != null) throw new InvalidOperationException(falla.Message, falla);
    }

    public static List<App> Lista()
    {
        lock (candado)
        {
            if ((DateTime.UtcNow - leida).TotalSeconds < 60) return lista;
            var r = new List<App>();
            EnSTA(delegate
            {
                dynamic shell = Activator.CreateInstance(Type.GetTypeFromProgID("Shell.Application"));
                foreach (dynamic x in shell.NameSpace("shell:AppsFolder").Items())
                {
                    string id = x.Path, n = ("" + x.Name).Trim();
                    if (string.IsNullOrEmpty(id) || string.IsNullOrEmpty(n) || id.Contains("\"") || id.Contains("://")) continue;
                    if (Regex.IsMatch(n, "desinstal|uninstall", RegexOptions.IgnoreCase)) continue;
                    r.Add(new App { Id = id, Nombre = n });
                }
            });
            lista = r.OrderBy(a => a.Nombre, StringComparer.CurrentCultureIgnoreCase).ToList();
            leida = DateTime.UtcNow;
            return lista;
        }
    }

    // INPUT de Windows en 64 bits: el tipo 0 es raton y la union empieza en el byte 8.
    [StructLayout(LayoutKind.Explicit, Size = 40)]
    struct Entrada { [FieldOffset(0)] public int tipo; [FieldOffset(8)] public int dx; [FieldOffset(32)] public IntPtr extra; }
    [DllImport("user32.dll")] static extern uint SendInput(uint n, ref Entrada e, int largo);
    [DllImport("user32.dll")] static extern bool AllowSetForegroundWindow(int proceso);

    static App Buscar(string id) { return lista.FirstOrDefault(a => a.Id == id); }

    public static object[] Elegidos()
    {
        return elegidos.Select(id => { var a = Buscar(id); return a == null ? null : (object)new { id = a.Id, nombre = a.Nombre }; }).ToArray();
    }

    static void Guardar() { File.WriteAllLines(archivo, elegidos, new UTF8Encoding(false)); }

    public static void Cambiar(int i, string id)
    {
        if (id != "" && Buscar(id) == null) throw new ArgumentException("programa desconocido");
        lock (candado) { elegidos[i] = id; Guardar(); }
    }

    public static void Abrir(int i)
    {
        var a = Buscar(elegidos[i]);
        if (a == null) throw new ArgumentException("espacio vacio");
        // Windows solo deja pasar al frente a quien recibio la ultima entrada: mover el raton 0 pixeles cuenta como tal.
        var e = new Entrada();
        SendInput(1, ref e, Marshal.SizeOf(typeof(Entrada)));
        AllowSetForegroundWindow(-1);
        // El explorador lo abre como si se tocara en el menu Inicio.
        using (Process.Start("explorer.exe", "\"shell:AppsFolder\\" + a.Id + "\"")) { }
        Registro.Anotar("Se abrio " + a.Nombre);
    }

    [ComImport, Guid("bcc18b79-ba16-442f-80c4-8a59c30c463b"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IFabrica { void GetImage(Size t, int banderas, out IntPtr hbm); }
    [DllImport("shell32.dll", CharSet = CharSet.Unicode, PreserveSig = false)]
    static extern void SHCreateItemFromParsingName(string n, IntPtr c, ref Guid iid, [MarshalAs(UnmanagedType.Interface)] out IFabrica f);
    [DllImport("gdi32.dll")] static extern bool DeleteObject(IntPtr h);
    [DllImport("gdi32.dll")] static extern int GetDIBits(IntPtr dc, IntPtr h, uint ini, uint n, IntPtr bits, ref Cabecera c, uint uso);
    [DllImport("user32.dll")] static extern IntPtr GetDC(IntPtr v);
    [DllImport("user32.dll")] static extern int ReleaseDC(IntPtr v, IntPtr dc);
    [StructLayout(LayoutKind.Sequential)]
    struct Cabecera { public int largo, ancho, alto; public short planos, bits; public int comp, tam, x, y, usados, imp; }

    public static byte[] Icono(int i)
    {
        var id = elegidos[i];
        if (Buscar(id) == null) return null;
        lock (iconos)
        {
            byte[] r;
            if (iconos.TryGetValue(id, out r)) return r;
            EnSTA(delegate
            {
                const int L = 128;
                var iid = typeof(IFabrica).GUID; IFabrica f; IntPtr h;
                SHCreateItemFromParsingName("shell:AppsFolder\\" + id, IntPtr.Zero, ref iid, out f);
                f.GetImage(new Size(L, L), 4, out h);
                var dc = GetDC(IntPtr.Zero);
                try
                {
                    var c = new Cabecera { largo = 40, ancho = L, alto = -L, planos = 1, bits = 32 };
                    using (var b = new Bitmap(L, L, PixelFormat.Format32bppPArgb))
                    {
                        var d = b.LockBits(new Rectangle(0, 0, L, L), ImageLockMode.WriteOnly, PixelFormat.Format32bppPArgb);
                        GetDIBits(dc, h, 0, L, d.Scan0, ref c, 0);
                        b.UnlockBits(d);
                        using (var m = new MemoryStream()) { b.Save(m, ImageFormat.Png); r = m.ToArray(); }
                    }
                }
                finally { ReleaseDC(IntPtr.Zero, dc); DeleteObject(h); }
            });
            iconos[id] = r;
            return r;
        }
    }
}
