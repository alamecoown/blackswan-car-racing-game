p="/workspace/blackswan-racing-game/app/src/main/assets/www/css/style.css"
s=open(p).read()
old=".splash-screen { align-items: center; justify-content: center; padding: 20px; text-align: center; background: linear-gradient(155deg, #0b0d11 0%, #171c26 55%, #1d1216 100%); }"
new=(".splash-screen { align-items: center; justify-content: center; padding: 20px; text-align: center; background: linear-gradient(180deg, rgba(7,8,14,0.35) 0%, rgba(7,8,14,0.72) 100%), url('../img/hero-keyart.jpg') center/cover no-repeat, #0b0d11; }\n"
     "@media (orientation: portrait) { .splash-screen { background: linear-gradient(180deg, rgba(7,8,14,0.25) 0%, rgba(7,8,14,0.75) 100%), url('../img/hero-portrait.jpg') center/cover no-repeat, #0b0d11; } }")
print("found", old in s)
s=s.replace(old,new)
s += "\n#screen-hub { background: linear-gradient(180deg, rgba(8,10,16,0.78), rgba(8,10,16,0.92)), url('../img/hero-keyart.jpg') center/cover no-repeat; }\n.splash-card { background: rgba(12,15,22,0.78) !important; backdrop-filter: blur(6px); }\n"
open(p,"w").write(s)
