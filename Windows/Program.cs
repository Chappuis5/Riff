using System;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Windows.Forms;
using Microsoft.Web.WebView2.Core;
using Microsoft.Web.WebView2.WinForms;

namespace Riff {
    internal sealed class Workshop : Form {
        private const string Host = "riff.local.invalid";
        private const string StartUrl = "https://" + Host + "/index.html";
        private const string RuntimeUrl = "https://go.microsoft.com/fwlink/p/?LinkId=2124703";
        private readonly bool smoke;
        private readonly WebView2 web = new WebView2();
        private readonly Timer timer = new Timer { Interval = 45000 };

        [STAThread]
        static int Main(string[] args) {
            var test = Array.IndexOf(args, "--self-test") >= 0;
            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);
            Environment.ExitCode = test ? 1 : 0;
            using (var app = new Workshop(test)) Application.Run(app);
            return Environment.ExitCode;
        }

        private Workshop(bool test) {
            smoke = test;
            Text = "Riff · Atelier de musique";
            Icon = Icon.ExtractAssociatedIcon(Application.ExecutablePath);
            StartPosition = FormStartPosition.CenterScreen;
            Size screen = Screen.FromPoint(Cursor.Position).WorkingArea.Size;
            Size = new Size(Math.Min(screen.Width, 1170), Math.Min(screen.Height, 840));
            MinimumSize = new Size(640, 480);
            BackColor = web.DefaultBackgroundColor = Color.FromArgb(22, 22, 27);
            web.Dock = DockStyle.Fill;
            Controls.Add(web);
            Shown += async (_, __) => {
                if (smoke) {
                    timer.Tick += (s, e) => Close();
                    timer.Start();
                }
                try {
                    string site = Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "site");
                    if (!File.Exists(Path.Combine(site, "index.html")))
                        throw new FileNotFoundException("Le fichier site\\index.html est introuvable. Extrais toute l’archive ou réinstalle Riff.");
                    string data = smoke ? Path.Combine(Path.GetTempPath(), "RiffTest-" + Guid.NewGuid())
                        : Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "Riff", "Profile");
                    var env = await CoreWebView2Environment.CreateAsync(userDataFolder: data);
                    await web.EnsureCoreWebView2Async(env);
                    var core = web.CoreWebView2;
                    core.Settings.AreDevToolsEnabled = false;
                    core.Settings.AreDefaultContextMenusEnabled = false;
                    core.Settings.IsStatusBarEnabled = false;
                    core.Settings.AreHostObjectsAllowed = false;
                    core.Settings.IsWebMessageEnabled = false;
                    core.SetVirtualHostNameToFolderMapping(Host, site, CoreWebView2HostResourceAccessKind.Deny);
                    core.NavigationStarting += (s, e) => {
                        if (e.Uri == StartUrl) return;
                        e.Cancel = true;
                        if (e.IsUserInitiated) Credit(e.Uri);
                    };
                    core.NewWindowRequested += (s, e) => {
                        e.Handled = true;
                        if (e.IsUserInitiated) Credit(e.Uri);
                    };
                    core.PermissionRequested += (s, e) => {
                        if (e.PermissionKind != CoreWebView2PermissionKind.Microphone || !Uri.TryCreate(e.Uri, UriKind.Absolute, out var u) || u.Host != Host || u.Scheme != "https")
                            e.State = CoreWebView2PermissionState.Deny;
                    };
                    core.NavigationCompleted += async (s, e) => {
                        if (core.Source != StartUrl && e.WebErrorStatus == CoreWebView2WebErrorStatus.OperationCanceled) return;
                        if (!e.IsSuccess) { Fail("Le cours local ne peut pas s’ouvrir. " + e.WebErrorStatus); return; }
                        if (!smoke || core.Source != StartUrl) return;
                        try {
                            var result = await core.ExecuteScriptAsync(@"(() => {
                                const select = document.getElementById('instrument');
                                for (const id of ['electric','acoustic','piano']) {
                                    select.value = id;
                                    select.dispatchEvent(new Event('change'));
                                    if (!document.querySelector('#stage button') || !localStorage.getItem('riff.web.v2')) return false;
                                    const expert = document.querySelectorAll('[data-level]')[3];
                                    expert.click();
                                    const selected = document.querySelector('[data-level][aria-pressed=true]');
                                    if (selected?.dataset.level !== '3') return false;
                                    const lessons = document.querySelectorAll('button.lesson:not(:disabled)');
                                    if (lessons.length !== 4) return false;
                                    lessons[0].click();
                                    if (!document.getElementById('example') || !document.querySelector('#stage h1')) return false;
                                    document.getElementById('path').click();
                                    if (document.querySelector('[data-level][aria-pressed=true]')?.dataset.level !== '3') return false;
                                    document.getElementById('songs').click();
                                    if (!document.getElementById('song') || !document.querySelector(id === 'piano' ? '[data-pitch]' : '.tick')) return false;
                                    document.getElementById('path').click();
                                }
                                return true;
                            })()");
                            if (result == "true") Environment.ExitCode = 0;
                            Close();
                        } catch (Exception err) { Fail(err.Message); }
                    };
                    web.AllowExternalDrop = false;
                    core.Navigate(StartUrl);
                } catch (WebView2RuntimeNotFoundException) {
                    if (!smoke && MessageBox.Show(this, "Riff a besoin de Microsoft Edge WebView2. Ouvrir le téléchargement Microsoft, puis relancer Riff après installation ?", "Riff", MessageBoxButtons.YesNo) == DialogResult.Yes)
                        OpenLink(RuntimeUrl);
                    Environment.ExitCode = 1;
                    Close();
                } catch (Exception ex) { Fail(ex.Message); }
            };
            FormClosed += (s, e) => timer.Dispose();
        }

        private void Fail(string reason) {
            Environment.ExitCode = 1;
            if (!smoke) MessageBox.Show(this, reason, "Riff", MessageBoxButtons.OK, MessageBoxIcon.Error);
            Close();
        }

        private static void Credit(string url) {
            if (Uri.TryCreate(url, UriKind.Absolute, out var u) && u.Scheme == "https"
                && (u.Host == "github.com" || u.Host == "freepats.zenvoid.org")) OpenLink(u.AbsoluteUri);
        }

        private static void OpenLink(string url) {
            try { Process.Start(new ProcessStartInfo(url) { UseShellExecute = true }); }
            catch (System.ComponentModel.Win32Exception) { MessageBox.Show(url, "Riff"); }
        }
    }
}
