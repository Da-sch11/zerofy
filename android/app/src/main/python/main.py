from fastapi import FastAPI, HTTPException, BackgroundTasks, Request
from fastapi.responses import FileResponse, StreamingResponse, Response
from pydantic import BaseModel
import yt_dlp
import os
import tempfile
import shutil
import urllib.request

app = FastAPI()

class SearchQuery(BaseModel):
    query: str

COMMON_YDL_OPTS = {
    'quiet': True,
    'socket_timeout': 30,
    'nocheckcertificate': True,
    'geo_bypass': True,
    'extractor_args': {
        'youtube': {
            'player_client': ['tv_embedded', 'android', 'web'],
        }
    },
    'http_headers': {
        'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/121.0.0.0 Safari/537.36',
    }
}

@app.post("/search")
def search_songs(query: SearchQuery):
    ydl_opts = {
        **COMMON_YDL_OPTS,
        'format': 'bestaudio/best',
        'noplaylist': True,
        'extract_flat': 'in_playlist',
        'default_search': 'ytsearch15',
    }
    with yt_dlp.YoutubeDL(ydl_opts) as ydl:
        try:
            info = ydl.extract_info(f"ytsearch15:{query.query}", download=False)
            entries = info.get('entries', [])
            results = []
            for entry in entries:
                if not entry.get('title'): continue
                
                thumbnails = entry.get('thumbnails', [])
                thumbnail_url = thumbnails[-1]['url'] if thumbnails else ''
                
                results.append({
                    'id': entry.get('id'),
                    'title': entry.get('title'),
                    'artist': entry.get('uploader') or entry.get('channel', 'Desconocido'),
                    'duration': entry.get('duration'),
                    'thumbnail': thumbnail_url
                })
            return {"results": results}
        except Exception as e:
            raise HTTPException(status_code=500, detail=str(e))

@app.get("/stream/{video_id}")
def get_stream_url(video_id: str):
    ydl_opts = {
        **COMMON_YDL_OPTS,
        'format': 'bestaudio/best',
    }
    with yt_dlp.YoutubeDL(ydl_opts) as ydl:
        try:
            info = ydl.extract_info(f"https://www.youtube.com/watch?v={video_id}", download=False)
            url = info.get('url')
            if not url:
                raise HTTPException(status_code=404, detail="Stream no encontrado")
            return {"stream_url": url}
        except Exception as e:
            raise HTTPException(status_code=500, detail=str(e))

@app.api_route("/stream_audio/{video_id}", methods=["GET", "HEAD"])
def stream_audio(video_id: str, request: Request):
    ydl_opts = {
        **COMMON_YDL_OPTS,
        'format': 'bestaudio/best',
    }
    url = None
    with yt_dlp.YoutubeDL(ydl_opts) as ydl:
        try:
            info = ydl.extract_info(f"https://www.youtube.com/watch?v={video_id}", download=False)
            url = info.get('url')
        except Exception:
            try:
                search_info = ydl.extract_info(f"ytsearch3:{video_id} audio", download=False)
                entries = search_info.get('entries', [])
                for entry in entries:
                    if entry.get('id') != video_id and entry.get('url'):
                        url = entry.get('url')
                        break
            except Exception:
                pass

    if not url:
        raise HTTPException(status_code=404, detail="Stream no encontrado o restringido")
    
    if request.method == "HEAD":
        return Response(status_code=200, headers={'Accept-Ranges': 'bytes', 'Content-Type': 'audio/mp4'})

    headers = {
        'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/121.0.0.0 Safari/537.36',
        'Accept': '*/*',
    }
    range_header = request.headers.get('range')
    if range_header:
        headers['Range'] = range_header

    req = urllib.request.Request(url, headers=headers)
    res = urllib.request.urlopen(req)

    res_headers = {}
    if res.headers.get('Content-Length'):
        res_headers['Content-Length'] = res.headers.get('Content-Length')
    if res.headers.get('Content-Range'):
        res_headers['Content-Range'] = res.headers.get('Content-Range')
    if res.headers.get('Accept-Ranges'):
        res_headers['Accept-Ranges'] = res.headers.get('Accept-Ranges')

    def iterfile():
        while True:
            chunk = res.read(64 * 1024)
            if not chunk:
                break
            yield chunk

    return StreamingResponse(
        iterfile(),
        status_code=res.status,
        headers=res_headers,
        media_type=res.headers.get('Content-Type', 'audio/mp4')
    )

@app.get("/download/{video_id}")
def download_song(video_id: str, background_tasks: BackgroundTasks, quality: str = "high"):
    audio_quality = '320' if quality == "high" else '128'
    temp_dir = tempfile.mkdtemp()
    out_template = os.path.join(temp_dir, 'audio.%(ext)s')

    ydl_opts_mp3 = {
        **COMMON_YDL_OPTS,
        'format': 'bestaudio/best',
        'outtmpl': out_template,
        'postprocessors': [
            {
                'key': 'FFmpegExtractAudio',
                'preferredcodec': 'mp3',
                'preferredquality': audio_quality,
            }
        ],
    }

    ydl_opts_raw = {
        **COMMON_YDL_OPTS,
        'format': 'bestaudio[ext=m4a]/bestaudio/best',
        'outtmpl': out_template,
    }

    download_success = False

    try:
        with yt_dlp.YoutubeDL(ydl_opts_mp3) as ydl:
            ydl.extract_info(f"https://www.youtube.com/watch?v={video_id}", download=True)
            download_success = True
    except Exception:
        download_success = False

    if not download_success:
        try:
            with yt_dlp.YoutubeDL(ydl_opts_raw) as ydl:
                ydl.extract_info(f"https://www.youtube.com/watch?v={video_id}", download=True)
                download_success = True
        except Exception as e:
            shutil.rmtree(temp_dir, ignore_errors=True)
            raise HTTPException(status_code=500, detail=f"Error descargando audio: {e}")

    files = [os.path.join(temp_dir, f) for f in os.listdir(temp_dir) if os.path.isfile(os.path.join(temp_dir, f))]
    if files:
        downloaded_file = files[0]
        ext = os.path.splitext(downloaded_file)[1].lower()
        media_type = 'audio/mpeg' if ext == '.mp3' else ('audio/mp4' if ext == '.m4a' else 'audio/webm')
        
        background_tasks.add_task(shutil.rmtree, temp_dir, ignore_errors=True)
        return FileResponse(
            path=downloaded_file,
            filename=os.path.basename(downloaded_file),
            media_type=media_type
        )
    else:
        shutil.rmtree(temp_dir, ignore_errors=True)
        raise HTTPException(status_code=500, detail="No se pudo obtener el archivo de audio")

def run_server():
    import uvicorn
    uvicorn.run(app, host="127.0.0.1", port=8000)

if __name__ == "__main__":
    run_server()
