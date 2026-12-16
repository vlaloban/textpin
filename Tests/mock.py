from http.server import BaseHTTPRequestHandler, HTTPServer
import json,sys
class Handler(BaseHTTPRequestHandler):
    def reply(self,status,data):
        self.send_response(status)
        if status==307:self.send_header("Location","/v1/models")
        self.send_header("Content-Type","application/json")
        self.end_headers()
        self.wfile.write(json.dumps(data).encode())
    def do_GET(self):
        if self.path=='/redirect/models':return self.reply(307,{})
        if self.headers.get("Authorization")!="Bearer test-only":return self.reply(401,{})
        assert self.path=='/v1/models'
        self.reply(200,dict(data=[dict(id="demo")]))
    def do_POST(self):
        assert self.headers.get("Authorization")=="Bearer test-only"
        payload=json.loads(self.rfile.read(int(self.headers['Content-Length'])))
        assert payload["model"]=="demo"
        if self.path=='/v1/chat/completions':
            assert "reasoning_effort" not in payload
            user=payload['messages'][1]['content']
            if user!='Connection check':
                assert json.loads(user)['screen']==''
            self.reply(200,dict(choices=[dict(message=dict(content="OK"))]))
        else:
            assert self.path=='/v1/responses'
            assert payload["reasoning"]["effort"]=="low"
            self.reply(200,dict(output=[dict(content=[dict(text="OK")])]))
server=HTTPServer(('127.0.0.1',0),Handler)
print(server.server_port,flush=True)
server.serve_forever()
