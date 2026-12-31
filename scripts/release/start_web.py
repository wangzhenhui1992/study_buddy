"""Run the extracted Study Buddy Web package on this computer only."""
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
import sys

HOST = '127.0.0.1'
PORT = 18438
ROOT = Path(__file__).resolve().parent / 'web'


class LocalFiles(SimpleHTTPRequestHandler):
    extensions_map = {
        **SimpleHTTPRequestHandler.extensions_map,
        '.js': 'text/javascript',
        '.mjs': 'text/javascript',
        '.wasm': 'application/wasm',
        '.mp3': 'audio/mpeg',
        '.sbp': 'application/octet-stream',
    }

    def log_message(self, *args):
        pass

    def list_directory(self, path):
        self.send_error(404)

    def send_head(self):
        if self.headers.get('Host') != f'{HOST}:{PORT}':
            self.send_error(403)
            return None
        path = Path(self.translate_path(self.path)).resolve()
        if path != ROOT and ROOT not in path.parents:
            self.send_error(403)
            return None
        return super().send_head()

    def end_headers(self):
        self.send_header('Cache-Control', 'no-cache')
        self.send_header('X-Content-Type-Options', 'nosniff')
        self.send_header('X-Frame-Options', 'DENY')
        super().end_headers()


def main():
    if not (ROOT / 'index.html').is_file():
        sys.exit('请先完整解压 Web 压缩包，保留 start_web.py 旁边的 web 目录。')
    try:
        server = ThreadingHTTPServer((HOST, PORT), partial(LocalFiles, directory=str(ROOT)))
    except OSError:
        sys.exit('端口 18438 暂时不可用。请检查是否已启动，先关闭旧窗口再重试。')
    with server:
        print(f'学伴冒险已就绪。请在此电脑的浏览器中打开 http://{HOST}:{PORT}/')
        print(f'家长可在 http://{HOST}:{PORT}/Courses.html 筛选或打印分册目录。')
        print('请保持这个窗口开启。退出前记得另存学习档案，按 Ctrl+C 可停止。', flush=True)
        try:
            server.serve_forever()
        except KeyboardInterrupt:
            pass


if __name__ == '__main__':
    main()
