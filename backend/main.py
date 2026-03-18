from fastapi import FastAPI, Depends
from fastapi.middleware.cors import CORSMiddleware
from fastapi.staticfiles import StaticFiles
from fastapi import UploadFile, File, Form
import shutil
from pydantic import BaseModel
from sqlalchemy import create_engine, Column, Integer, String, Boolean
from sqlalchemy.orm import declarative_base, sessionmaker, Session


app = FastAPI()

SQLALCHEMY_DATABASE_URL = "sqlite:///./immotok.db"

engine = create_engine(
    SQLALCHEMY_DATABASE_URL,
    connect_args={"check_same_thread": False}
)

SessionLocal = sessionmaker(bind=engine)

Base = declarative_base()


# ✅ MODELE USER
class UserDB(Base):
    __tablename__ = "users"

    id = Column(Integer, primary_key=True, index=True)
    username = Column(String, unique=True)
    password = Column(String)
    role = Column(String, default="user")


# ✅ CRÉER LA TABLE (OBLIGATOIRE)
print("Creation de la base...")
Base.metadata.create_all(bind=engine)


# 🔹 SCHÉMA API
class User(BaseModel):
    username: str
    password: str
    role: str = "user"

videos = []

users = []

# Autoriser Flutter Web
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# dossier des vidéos
app.mount("/uploads", StaticFiles(directory="uploads"), name="uploads")


@app.get("/")
def home():
    return {"message": "ImmoTok backend fonctionne"}


@app.get("/feed")
def get_feed():
    db = SessionLocal()
    videos = db.query(VideoDB).all()
    db.close()

    return [
        {
            "title": v.title,
            "city": v.city,
            "price": v.price,
            "description": v.description,
            "video_url": f"http://127.0.0.1:8000/uploads/{v.filename}",
            "username": v.username  # 🔥 AJOUT
        }
        for v in videos
    ]


from fastapi import Form, File, UploadFile

@app.post("/upload_video")
async def upload_video(
    file: UploadFile = File(...),
    title: str = Form(...),
    city: str = Form(...),
    price: str = Form(...),
    description: str = Form(...),
    username: str = Form(...)
):
    print("REÇU:", title, city, price, description, username)

    filepath = f"uploads/{file.filename}"

    with open(filepath, "wb") as buffer:
        buffer.write(await file.read())

    db = SessionLocal()

    video = VideoDB(
        title=title,
        city=city,
        price=price,
        description=description,
        filename=file.filename,
        username=username
    )

    db.add(video)
    db.commit()
    db.close()

    return {"message": "Vidéo uploadée"}


@app.post("/register")
def register(user: User):
    db = SessionLocal()

    if user.username == "" or user.password == "":
        return {"error": "Champs vides"}

    existing_user = db.query(UserDB).filter(
        UserDB.username == user.username
    ).first()

    if existing_user:
        db.close()
        return {"error": "Utilisateur existe déjà"}

    new_user = UserDB(
        username=user.username,
        password=user.password,
        role=user.role
    )

    db.add(new_user)
    db.commit()
    db.close()

    return {"message": "Utilisateur créé"}

@app.post("/login")
def login(user: User):
    db = SessionLocal()

    db_user = db.query(UserDB).filter(
        UserDB.username == user.username,
        UserDB.password == user.password
    ).first()

    db.close()

    if db_user:
        return {"message": "Connexion réussie"}
    else:
        return {"error": "Identifiants incorrects"}


class VideoDB(Base):
    __tablename__ = "videos"

    id = Column(Integer, primary_key=True, index=True)
    title = Column(String)
    city = Column(String)
    price = Column(String)
    description = Column(String)
    filename = Column(String)

    # 🔥 IMPORTANT
    username = Column(String)
    is_premium = Column(Boolean, default=False)

Base.metadata.create_all(bind=engine)

def get_db():
    db = sessionmaker(autocommit=False, autoflush=False, bind=engine) ()
    try:
        yield db
    finally:
        db.close()

@app.post("/make_premium/{video_id}")
def make_premium(video_id: int, db: Session = Depends(get_db)):
    video = db.query(VideoDB).filter(VideoDB.id == video_id).first()

    if video:
        video.is_premium = True
        db.commit()
        return {"message": "Vidéo premium activée"}

    return {"error": "Vidéo non trouvée"}