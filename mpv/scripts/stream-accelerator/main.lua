local u=require 'mp.utils'
local opts={enabled=true,connections=8}
require('mp.options').read_options(opts,'stream-accelerator')
local bin=mp.get_script_directory()..'/bin/accelerator'
local session, resume, showing
local function state()
    if not session then return end
    local f=io.open(session.dir..'/state','r')
    if f then local data=f:read('*a'); f:close(); return u.parse_json(data) end
end
local function stop()
    local s=session
    session=nil
    if not s then return end
    if s.id then mp.abort_async_command(s.id) end
    os.remove(s.dir..'/state'); os.remove(s.dir..'/state.new'); os.remove(s.dir)
end
local function candidate(url)
    local path=url:lower():match('^[^?#]+') or ''
    return path:match('^https?://') and not path:match('%.m3u8?$') and not path:match('%.mpd$')
        and not path:match('^http://127%.0%.0%.1:') and not path:match('%.html?$')
end
local function fallback()
    if session then
        mp.set_property('stream-open-filename',session.source)
        stop()
        mp.osd_message('加速不可用，已使用直连',3)
    end
end
mp.add_hook('on_load',10,function(hook)
    stop()
    local url=mp.get_property('stream-open-filename','')
    -- mpv:// handlers may decode the original path before passing it to curl.
    -- Preserve existing percent escapes, literal plus signs and signed queries.
    if url:match('^https?://') then
        local clean=url:gsub('[%s\128-\255]',function(c) return string.format('%%%02X',c:byte()) end)
        if clean~=url then
            mp.set_property('stream-open-filename',clean)
            url=clean
        end
    end
    if not opts.enabled or not candidate(url) then return end
    local tmp=mp.command_native({name='subprocess',args={'/usr/bin/mktemp','-d','/tmp/mpv-net.XXXXXXXX'},capture_stdout=true})
    if not tmp or tmp.status~=0 then return end
    local s={dir=tmp.stdout:gsub('%s+$',''),source=url}
    session=s
    local params={URL=url,Dir=s.dir,N=opts.connections,UA=mp.get_property('user-agent','pan.baidu.com'),
        Headers=mp.get_property_native('http-header-fields',{})}
    if #params.Headers==0 then params.Headers=nil end
    hook:defer()
    local deadline=mp.get_time()+7
    s.id=mp.command_native_async({name='subprocess',args={bin},stdin_data=u.format_json(params),playback_only=false},
        function() s.done=true; s.id=nil end)
    local timer
    timer=mp.add_periodic_timer(0.05,function()
        local data=state()
        if session~=s or s.done or data or mp.get_time()>deadline then
            timer:kill()
            if session==s then
                if data and not s.done then mp.set_property('stream-open-filename',data.url)
                else fallback() end
            end
            hook:cont()
        end
    end)
end)
mp.add_hook('on_load_fail',10,fallback)
mp.register_event('end-file',stop)
mp.register_event('shutdown',stop)
mp.register_event('file-loaded',function()
    if resume and resume.url==mp.get_property('path') then
        mp.commandv('seek',resume.pos,'absolute+exact')
        mp.set_property_native('pause',resume.paused)
    end
    resume=nil
end)
local function menu(cmd)
    local s=state()
    local items={}
    local function add(title,hint,value)
        table.insert(items,{title=title,hint=hint,value=value or 'ignore',selectable=value~=nil})
    end
    add('网络加速',opts.enabled and '已启用 · 点击关闭' or '已关闭 · 点击开启','script-message net-set toggle')
    if s then
        local now=mp.get_time()
        if session.time and now>session.time then
            session.rate=(s.bytes-session.bytes)/(now-session.time)/1e6
        end
        session.time,session.bytes=now,s.bytes
        add('下载速度',string.format('%.2f MB/s',session.rate or 0))
        add('活跃连接',s.active..' / '..opts.connections)
    else add('当前播放','直连或本地') end
    add('缓冲时长',string.format('%.1f 秒',mp.get_property_number('demuxer-cache-duration',0)))
    add('视频码率',string.format('%.1f Mbps',mp.get_property_number('video-bitrate',0)/1e6))
    add('硬件解码',mp.get_property('hwdec-current','无'))
    for _,n in ipairs({4,8,16,32}) do
        add(n..' 个连接',opts.connections==n and '✓' or '','script-message net-set '..n)
    end
    add('恢复默认设置','','script-message net-set reset')
    mp.commandv('script-message-to','uosc',cmd,u.format_json({type='net-status',title='网络加速',items=items,on_close='script-message net-close'}))
end
mp.register_script_message('net-menu',function() showing=true; menu('open-menu') end)
mp.register_script_message('net-close',function() showing=false end)
mp.add_periodic_timer(1,function() if showing then menu('update-menu') end end)
mp.register_script_message('net-set',function(v)
    if v=='toggle' then opts.enabled=not opts.enabled
    elseif v=='reset' then opts.enabled=true;opts.connections=8
    elseif v=='4' or v=='8' or v=='16' or v=='32' then opts.connections=tonumber(v)
    else return end
    local path=mp.command_native({'expand-path','~~/script-opts/stream-accelerator.conf'})
    local f=io.open(path,'w')
    if f then f:write('enabled=',opts.enabled and 'yes' or 'no','\nconnections=',opts.connections,'\n'); f:close() end
    local url=mp.get_property('path','')
    if candidate(url) and mp.get_property_native('seekable') then
        resume={url=url,pos=mp.get_property_number('time-pos',0),paused=mp.get_property_native('pause')}
        mp.commandv('playlist-play-index',mp.get_property_number('playlist-pos'))
    end
end)
