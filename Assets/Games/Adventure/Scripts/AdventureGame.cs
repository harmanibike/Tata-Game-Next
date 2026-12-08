using UnityEngine;
using UnityEngine.SceneManagement;
using UnityEngine.UI;
using UnityEngine.EventSystems;
using System.Collections.Generic;

namespace TataGame.Games.Adventure
{
    public sealed class AdventureGame : MonoBehaviour
    {
        private Rigidbody2D playerBody;
        private Transform player;
        private SpriteRenderer playerSprite;
        private Sprite[] playerFrames;
        private float animationClock;
        private readonly List<ParallaxLayer> parallaxLayers = new List<ParallaxLayer>();
        private readonly Dictionary<int, Sprite> terrainSpriteCache = new Dictionary<int, Sprite>();
        private Sprite detailedCoinSprite;
        private Sprite enemySprite;
        private Sprite foliageSprite;
        private Sprite barkSprite;
        private Camera gameCamera;
        private Text hud;
        private int coins;
        private int lives = 3;
        private int currentLevel;
        private Vector3 checkpointPosition = new Vector3(-3, -.9f, 0);
        private bool checkpointReached;
        private bool finished;
        private float horizontal;
        private float touchAxis;
        private bool jumpQueued;
        private bool grounded;
        private float moveSpeed = 6.2f;
        private float jumpForce = 12.5f;

        private void Start()
        {
            Screen.orientation = ScreenOrientation.LandscapeLeft;
            currentLevel = Mathf.Clamp(PlayerPrefs.GetInt("TataGame.Adventure.CurrentLevel", 1), 1, 3);
            BuildWorld();
            BuildHud();
        }

        private void Update()
        {
            if (finished) return;
            var keyboardAxis = Input.GetAxisRaw("Horizontal");
            horizontal = Mathf.Abs(keyboardAxis) > .01f ? keyboardAxis : touchAxis;
            if (Input.GetKeyDown(KeyCode.Space) || Input.GetKeyDown(KeyCode.UpArrow) || Input.GetKeyDown(KeyCode.W)) jumpQueued = true;
            if (player.position.y < -8f) ResetPlayer();
            UpdatePlayerAnimation();
            UpdateCamera();
        }

        private void FixedUpdate()
        {
            if (playerBody == null || finished) return;
            var velocity = playerBody.velocity;
            velocity.x = horizontal * moveSpeed;
            playerBody.velocity = velocity;
            if (jumpQueued && grounded)
            {
                playerBody.velocity = new Vector2(playerBody.velocity.x, jumpForce);
                grounded = false;
            }
            jumpQueued = false;
        }

        public void SetMove(float value) { touchAxis = value; horizontal = value; }
        public void RequestJump() { jumpQueued = true; }

        private void BuildWorld()
        {
            gameCamera = Camera.main;
            if (gameCamera == null)
            {
                var cameraObject = new GameObject("Main Camera");
                cameraObject.tag = "MainCamera";
                gameCamera = cameraObject.AddComponent<Camera>();
            }
            gameCamera.orthographic = true;
            gameCamera.orthographicSize = 6.2f;
            gameCamera.backgroundColor = new Color(.43f, .72f, .94f);
            gameCamera.transform.position = new Vector3(0, 2, -10);
            BuildScenery();

            Color ground = currentLevel == 2 ? new Color(.24f,.48f,.68f) : currentLevel == 3 ? new Color(.48f,.25f,.20f) : new Color(.22f,.58f,.30f);
            Color platform = currentLevel == 2 ? new Color(.35f,.72f,.86f) : currentLevel == 3 ? new Color(.85f,.38f,.18f) : new Color(.25f,.62f,.34f);
            CreatePlatform("Start Island", new Vector2(0, -2.2f), new Vector2(13, 1), ground);
            if (currentLevel == 1)
            {
                CreatePlatform("Platform A", new Vector2(11, .1f), new Vector2(5, .7f), platform);
                CreatePlatform("Platform B", new Vector2(19, 2.1f), new Vector2(5, .7f), platform);
                CreatePlatform("Platform C", new Vector2(27, .1f), new Vector2(6, .7f), platform);
                CreatePlatform("Finish Island", new Vector2(37, -1.5f), new Vector2(12, 1), ground);
                for (int i = 0; i < 5; i++) CreateCoin(new Vector2(4 + i * 2, -.65f));
                for (int i = 0; i < 3; i++) CreateCoin(new Vector2(10 + i * 2, 1.15f));
                for (int i = 0; i < 3; i++) CreateCoin(new Vector2(26 + i * 1.6f, 1.15f));
                CreateEnemy(new Vector2(3, -1.25f), 2.0f);
                CreateEnemy(new Vector2(28, .95f), 2.5f);
                CreateCheckpoint(new Vector2(19, 3.25f));
                CreateGoal(new Vector2(40, -.25f));
            }
            else if (currentLevel == 2)
            {
                CreatePlatform("Ice Step A", new Vector2(9, .1f), new Vector2(4, .7f), platform);
                CreatePlatform("Ice Step B", new Vector2(16, 1.8f), new Vector2(4, .7f), platform);
                CreatePlatform("Ice Step C", new Vector2(23, -.1f), new Vector2(4, .7f), platform);
                CreatePlatform("Ice Step D", new Vector2(30, 1.7f), new Vector2(5, .7f), platform);
                CreatePlatform("Finish Island", new Vector2(39, -1.5f), new Vector2(12, 1), ground);
                for (int i = 0; i < 12; i++) CreateCoin(new Vector2(4 + i * 2.4f, i % 2 == 0 ? .9f : 2.7f));
                CreateEnemy(new Vector2(9, .95f), 1.6f);
                CreateEnemy(new Vector2(30, 2.75f), 2.0f);
                CreateCheckpoint(new Vector2(16, 2.95f));
                CreateGoal(new Vector2(42, -.25f));
            }
            else
            {
                CreatePlatform("Lava Step A", new Vector2(9, .6f), new Vector2(4, .7f), platform);
                CreatePlatform("Lava Step B", new Vector2(16, 2.3f), new Vector2(4, .7f), platform);
                CreatePlatform("Lava Step C", new Vector2(23, .6f), new Vector2(4, .7f), platform);
                CreatePlatform("Lava Step D", new Vector2(30, 2.3f), new Vector2(4, .7f), platform);
                CreatePlatform("Lava Step E", new Vector2(37, .6f), new Vector2(4, .7f), platform);
                CreatePlatform("Finish Island", new Vector2(46, -1.5f), new Vector2(12, 1), ground);
                for (int i = 0; i < 15; i++) CreateCoin(new Vector2(4 + i * 2.7f, i % 2 == 0 ? 1.5f : 3.1f));
                CreateEnemy(new Vector2(9, 1.45f), 1.8f);
                CreateEnemy(new Vector2(23, 1.45f), 1.8f);
                CreateEnemy(new Vector2(37, 1.45f), 1.8f);
                CreateCheckpoint(new Vector2(30, 3.45f));
                CreateGoal(new Vector2(49, -.25f));
            }
            CreatePlayer();
        }

        private void CreatePlayer()
        {
            var obj = new GameObject("Player");
            obj.transform.position = new Vector3(-3, -.9f, 0);
            obj.transform.localScale = new Vector3(.8f, 1.15f, 1);
            playerSprite = obj.AddComponent<SpriteRenderer>();
            playerFrames = new Sprite[] { MakePlayerSprite(0), MakePlayerSprite(1), MakePlayerSprite(2), MakePlayerSprite(3) };
            playerSprite.sprite = playerFrames[0];
            playerBody = obj.AddComponent<Rigidbody2D>();
            playerBody.freezeRotation = true;
            playerBody.collisionDetectionMode = CollisionDetectionMode2D.Continuous;
            var collider = obj.AddComponent<BoxCollider2D>();
            collider.size = Vector2.one;
            player = obj.transform;
            var feet = new GameObject("GroundCheck").transform;
            feet.SetParent(player, false);
            feet.localPosition = new Vector3(0, -.56f, 0);
            var feetCollider = feet.gameObject.AddComponent<CircleCollider2D>();
            feetCollider.isTrigger = true;
            feetCollider.radius = .12f;
            var check = feet.gameObject.AddComponent<GroundCheck>();
            check.owner = this;
        }

        private void CreatePlatform(string name, Vector2 position, Vector2 size, Color color)
        {
            var obj = new GameObject(name);
            obj.transform.position = position;
            obj.transform.localScale = size;
            var renderer = obj.AddComponent<SpriteRenderer>();
            renderer.sprite = GetTerrainSprite(color);
            renderer.sortingOrder = 1;
            var collider = obj.AddComponent<BoxCollider2D>();
            collider.size = Vector2.one;
            collider.sharedMaterial = new PhysicsMaterial2D { friction = .85f, bounciness = 0f };
        }

        private Sprite GetTerrainSprite(Color color)
        {
            int key = color.GetHashCode();
            Sprite cached;
            if (terrainSpriteCache.TryGetValue(key, out cached)) return cached;

            const int width = 128, height = 64;
            var texture = new Texture2D(width,height,TextureFormat.RGBA32,false);
            var pixels = new Color[width*height];
            bool ice = currentLevel == 2;
            bool lava = currentLevel == 3;
            Color top = ice ? new Color(.78f,.96f,1f) : lava ? new Color(1f,.48f,.16f) : new Color(.35f,.78f,.30f);
            Color edge = ice ? new Color(.22f,.48f,.67f) : lava ? new Color(.35f,.12f,.10f) : new Color(.22f,.12f,.07f);
            Color mid = ice ? color : lava ? new Color(.43f,.19f,.14f) : new Color(.43f,.25f,.13f);
            for (int y=0;y<height;y++)
            for (int x=0;x<width;x++)
            {
                float n = Mathf.Sin(x*.31f + y*.17f)*.035f + Mathf.Sin(x*.09f-y*.23f)*.025f;
                Color value;
                if (y >= 54)
                {
                    float shade = .92f + n;
                    value = top * shade;
                }
                else if (y >= 48)
                {
                    float t = (y-48)/6f;
                    value = Color.Lerp(mid,top,t);
                }
                else
                {
                    float t = y/48f;
                    value = Color.Lerp(edge,mid,t*.72f) * (1f+n);
                    if (y < 5 && (x%19 < 3)) value = Color.Lerp(value,Color.black,.22f);
                    if (y > 12 && y < 44 && ((x*7+y*13)%97 < 4))
                        value = Color.Lerp(value, ice ? Color.white : lava ? new Color(.9f,.42f,.22f) : new Color(.65f,.43f,.23f), .45f);
                }
                if (ice && y > 51 && (x%23 < 2)) value = Color.white;
                if (lava && y > 49 && (x%29 < 3)) value = new Color(1f,.82f,.32f);
                pixels[y*width+x] = value;
            }
            texture.SetPixels(pixels);
            texture.filterMode = FilterMode.Bilinear;
            texture.Apply();
            cached = Sprite.Create(texture,new Rect(0,0,width,height),new Vector2(.5f,.5f),64);
            terrainSpriteCache[key] = cached;
            return cached;
        }

        private void CreateCoin(Vector2 position)
        {
            var obj = new GameObject("Coin");
            obj.transform.position = position;
            obj.transform.localScale = Vector3.one * .62f;
            var renderer = obj.AddComponent<SpriteRenderer>();
            if (detailedCoinSprite == null) detailedCoinSprite = MakeCoinSprite();
            renderer.sprite = detailedCoinSprite;
            renderer.sortingOrder = 5;
            var collider = obj.AddComponent<CircleCollider2D>();
            collider.isTrigger = true;
            collider.radius = .42f;
            obj.AddComponent<CoinPickup>().game = this;
            obj.AddComponent<CoinFloat>();
        }

        private Sprite MakeCoinSprite()
        {
            const int side = 48;
            var texture = new Texture2D(side,side,TextureFormat.RGBA32,false);
            var pixels = new Color[side*side];
            Color gold = new Color(1f,.67f,.08f);
            Color bright = new Color(1f,.91f,.42f);
            Color dark = new Color(.58f,.29f,.025f);
            for (int y=0;y<side;y++)
            for (int x=0;x<side;x++)
            {
                float dx=(x-23.5f)/20f, dy=(y-23.5f)/22f;
                float d=dx*dx+dy*dy;
                Color col = new Color(0,0,0,0);
                if (d <= 1f) col = d > .78f ? dark : gold;
                if (d <= .66f && d >= .52f) col = bright;
                if (d < .42f) col = Color.Lerp(gold,bright,.35f);
                if (x>=13 && x<=17 && y>=27 && y<=35 && d<.8f) col = new Color(1f,.98f,.72f);
                pixels[y*side+x]=col;
            }
            texture.SetPixels(pixels);
            texture.filterMode=FilterMode.Bilinear;
            texture.Apply();
            return Sprite.Create(texture,new Rect(0,0,side,side),new Vector2(.5f,.5f),48);
        }

        private void CreateGoal(Vector2 position)
        {
            var obj = new GameObject("FinishFlag");
            obj.transform.position = position;
            obj.transform.localScale = new Vector3(.45f, 2.2f, 1);
            obj.AddComponent<SpriteRenderer>().sprite = MakeSprite(new Color(.95f,.25f,.2f));
            var collider = obj.AddComponent<BoxCollider2D>();
            collider.isTrigger = true;
            obj.AddComponent<FinishTrigger>().game = this;
        }

        private void CreateCheckpoint(Vector2 position)
        {
            var obj = new GameObject("Checkpoint");
            obj.transform.position = position;
            obj.transform.localScale = new Vector3(.35f, 1.6f, 1);
            obj.AddComponent<SpriteRenderer>().sprite = MakeSprite(new Color(.15f, .85f, .95f));
            var collider = obj.AddComponent<BoxCollider2D>();
            collider.isTrigger = true;
            obj.AddComponent<CheckpointTrigger>().game = this;
        }

        internal void ReachCheckpoint()
        {
            if (player == null) return;
            checkpointPosition = new Vector3(player.position.x, player.position.y + .15f, 0);
            checkpointReached = true;
            UpdateHud();
        }

        private void CreateEnemy(Vector2 position, float patrolDistance)
        {
            var obj = new GameObject("Patrol Enemy");
            obj.transform.position = position;
            obj.transform.localScale = new Vector3(.9f, .9f, 1);
            var enemyRenderer = obj.AddComponent<SpriteRenderer>();
            if (enemySprite == null) enemySprite = MakeEnemySprite();
            enemyRenderer.sprite = enemySprite;
            enemyRenderer.sortingOrder = 4;
            obj.AddComponent<EnemyVisual>();
            var body = obj.AddComponent<Rigidbody2D>();
            body.bodyType = RigidbodyType2D.Kinematic;
            var collider = obj.AddComponent<BoxCollider2D>();
            collider.isTrigger = true;
            var patrol = obj.AddComponent<EnemyPatrol>();
            patrol.origin = position;
            patrol.distance = patrolDistance;
            patrol.speed = 1.7f;
            patrol.game = this;
        }

        internal void HitEnemy()
        {
            if (finished) return;
            lives--;
            if (lives <= 0)
            {
                finished = true;
                hud.text = "GAME OVER   COINS: " + coins;
                CreateRestartButton(hud.GetComponentInParent<Canvas>().transform);
                return;
            }
            ResetPlayer();
            UpdateHud();
        }

        internal void CollectCoin(GameObject coin)
        {
            if (coin == null) return;
            coins++;
            Destroy(coin);
            UpdateHud();
        }

        internal void Finish()
        {
            finished = true;
            int best = PlayerPrefs.GetInt("TataGame.Adventure.BestCoins", 0);
            if (coins > best)
            {
                best = coins;
                PlayerPrefs.SetInt("TataGame.Adventure.BestCoins", best);
                PlayerPrefs.Save();
            }
            int unlocked = PlayerPrefs.GetInt("TataGame.Adventure.UnlockedLevel", 1);
            if (currentLevel < 3 && currentLevel + 1 > unlocked)
            {
                PlayerPrefs.SetInt("TataGame.Adventure.UnlockedLevel", currentLevel + 1);
            }
            PlayerPrefs.Save();
            bool hasNext = currentLevel < 3;
            hud.text = "LEVEL " + currentLevel + " COMPLETE!   COINS: " + coins + "   BEST: " + best;
            CreateRestartButton(hud.GetComponentInParent<Canvas>().transform, hasNext ? "NEXT LEVEL" : "ALL LEVELS COMPLETE", hasNext);
        }

        private void BuildHud()
        {
            var canvasObject = new GameObject("HUD", typeof(Canvas), typeof(CanvasScaler), typeof(GraphicRaycaster));
            var canvas = canvasObject.GetComponent<Canvas>();
            canvas.renderMode = RenderMode.ScreenSpaceOverlay;
            var scaler = canvasObject.GetComponent<CanvasScaler>();
            scaler.uiScaleMode = CanvasScaler.ScaleMode.ScaleWithScreenSize;
            scaler.referenceResolution = new Vector2(1920,1080);
            hud = MakeText(canvasObject.transform, "LEVEL " + currentLevel + "     COINS  0     LIVES  3     SUPER PIXEL ADVENTURE", 28, TextAnchor.UpperLeft);
            hud.rectTransform.anchorMin = new Vector2(0,1);
            hud.rectTransform.anchorMax = new Vector2(1,1);
            hud.rectTransform.pivot = new Vector2(.5f,1);
            hud.rectTransform.sizeDelta = new Vector2(-80,75);
            hud.rectTransform.anchoredPosition = new Vector2(0,-28);
            CreateTouchButton(canvasObject.transform,"◀",new Vector2(90,90),new Vector2(90,90),-1);
            CreateTouchButton(canvasObject.transform,"▶",new Vector2(205,90),new Vector2(90,90),1);
            CreateTouchButton(canvasObject.transform,"JUMP",new Vector2(-130,90),new Vector2(180,100),2);
        }

        private void CreateRestartButton(Transform parent, string buttonLabel = "PLAY AGAIN", bool nextLevel = false)
        {
            var go = new GameObject("RestartButton", typeof(RectTransform), typeof(Image), typeof(Button));
            go.transform.SetParent(parent, false);
            var rect = go.GetComponent<RectTransform>();
            rect.anchorMin = new Vector2(.5f,.5f); rect.anchorMax = new Vector2(.5f,.5f); rect.sizeDelta = new Vector2(340,100);
            go.GetComponent<Image>().color = new Color(.05f,.12f,.22f,.95f);
            var label = MakeText(go.transform,buttonLabel,30,TextAnchor.MiddleCenter);
            label.rectTransform.anchorMin=Vector2.zero; label.rectTransform.anchorMax=Vector2.one; label.rectTransform.offsetMin=Vector2.zero; label.rectTransform.offsetMax=Vector2.zero;
            go.GetComponent<Button>().onClick.AddListener(() =>
            {
                if (nextLevel)
                {
                    PlayerPrefs.SetInt("TataGame.Adventure.CurrentLevel", currentLevel + 1);
                    PlayerPrefs.Save();
                }
                else if (finished && lives <= 0)
                {
                    PlayerPrefs.SetInt("TataGame.Adventure.CurrentLevel", currentLevel);
                    PlayerPrefs.Save();
                }
                SceneManager.LoadScene(SceneManager.GetActiveScene().buildIndex);
            });
        }

        private void CreateTouchButton(Transform parent,string label,Vector2 position,Vector2 size,int action)
        {
            var go = new GameObject("Control_"+label,typeof(RectTransform),typeof(Image),typeof(Button));
            go.transform.SetParent(parent,false);
            var rect=go.GetComponent<RectTransform>();
            rect.anchorMin=action==2?new Vector2(1,0):new Vector2(0,0);
            rect.anchorMax=action==2?new Vector2(1,0):new Vector2(0,0);
            rect.pivot=new Vector2(.5f,.5f);
            rect.anchoredPosition=position;
            rect.sizeDelta=size;
            go.GetComponent<Image>().color=new Color(.05f,.10f,.18f,.72f);
            var text=MakeText(go.transform,label,30,TextAnchor.MiddleCenter);
            text.rectTransform.anchorMin=Vector2.zero;text.rectTransform.anchorMax=Vector2.one;text.rectTransform.offsetMin=Vector2.zero;text.rectTransform.offsetMax=Vector2.zero;
            var button=go.GetComponent<Button>();
            if(action==2) button.onClick.AddListener(RequestJump);
            else
            {
                var trigger=go.AddComponent<EventTrigger>();
                var down=new EventTrigger.Entry { eventID=EventTriggerType.PointerDown };
                down.callback.AddListener(_=>SetMove(action));
                trigger.triggers.Add(down);
                var up=new EventTrigger.Entry { eventID=EventTriggerType.PointerUp };
                up.callback.AddListener(_=>SetMove(0));
                trigger.triggers.Add(up);
                var exit=new EventTrigger.Entry { eventID=EventTriggerType.PointerExit };
                exit.callback.AddListener(_=>SetMove(0));
                trigger.triggers.Add(exit);
            }
        }

        private Text MakeText(Transform parent,string value,int size,TextAnchor anchor)
        {
            var go=new GameObject("Text",typeof(RectTransform),typeof(Text));go.transform.SetParent(parent,false);
            var text=go.GetComponent<Text>();text.font=Resources.GetBuiltinResource<Font>("LegacyRuntime.ttf");text.text=value;text.fontSize=size;text.color=Color.white;text.alignment=anchor;text.fontStyle=FontStyle.Bold;
            return text;
        }

        private void UpdateHud(){ if(hud!=null) hud.text="LEVEL "+currentLevel+"     COINS  "+coins+"     LIVES  "+lives+"     "+(checkpointReached ? "CHECKPOINT SAVED" : "SUPER PIXEL ADVENTURE"); }
        private void UpdateCamera()
        {
            if (gameCamera == null || player == null) return;
            var target = new Vector3(player.position.x + 3, 2, -10);
            gameCamera.transform.position = Vector3.Lerp(gameCamera.transform.position, target, Time.deltaTime * 4f);
            for (int i = 0; i < parallaxLayers.Count; i++)
                parallaxLayers[i].UpdatePosition(gameCamera.transform.position.x);
        }

        private void BuildScenery()
        {
            Color far = currentLevel == 2 ? new Color(.48f,.70f,.82f) : currentLevel == 3 ? new Color(.35f,.22f,.32f) : new Color(.48f,.78f,.92f);
            Color near = currentLevel == 2 ? new Color(.35f,.58f,.72f) : currentLevel == 3 ? new Color(.55f,.22f,.16f) : new Color(.30f,.66f,.48f);
            Color foliage = currentLevel == 2 ? new Color(.65f,.88f,.94f) : currentLevel == 3 ? new Color(.28f,.13f,.12f) : new Color(.12f,.43f,.25f);
            CreateParallaxShape("Far Mountains", new Vector2(20, -1.0f), new Vector2(100, 7), far, 0.18f, ShapeKind.Mountains);
            CreateParallaxShape("Rolling Hills", new Vector2(20, -2.0f), new Vector2(100, 5), near, 0.38f, ShapeKind.Hills);

            if (currentLevel == 1)
            {
                CreateCircle("Sun", new Vector2(8, 7.2f), new Vector2(2.2f,2.2f), new Color(1f,.88f,.42f), -7);
                for (int i = 0; i < 9; i++)
                {
                    float x = -4 + i * 7.2f;
                    CreateCloud(new Vector2(x, 5.8f + (i % 3) * .65f));
                }
                for (int i = 0; i < 14; i++)
                {
                    float x = -5 + i * 4.4f;
                    CreateTree(x, -1.65f, foliage);
                }
            }
            else if (currentLevel == 2)
            {
                CreateCircle("Pale Sun", new Vector2(8, 7.2f), new Vector2(1.8f,1.8f), new Color(.85f,.96f,1f), -7);
                for (int i = 0; i < 8; i++) CreateCloud(new Vector2(-3 + i * 8, 6.2f));
                for (int i = 0; i < 12; i++) CreateIcePine(-4 + i * 5f, -1.7f);
            }
            else
            {
                CreateCircle("Distant Glow", new Vector2(9, 6.8f), new Vector2(2.8f,2.8f), new Color(1f,.42f,.12f), -7);
                for (int i = 0; i < 13; i++) CreateRockSpire(-4 + i * 4.6f, -1.7f, foliage);
            }
        }

        private enum ShapeKind { Circle, Mountains, Hills }

        private void CreateParallaxShape(string name, Vector2 position, Vector2 size, Color color, float factor, ShapeKind shape)
        {
            var obj = new GameObject(name);
            obj.transform.position = new Vector3(position.x, position.y, 5);
            obj.transform.localScale = new Vector3(size.x, size.y, 1);
            var renderer = obj.AddComponent<SpriteRenderer>();
            renderer.sprite = MakeShapeSprite(shape, color);
            renderer.sortingOrder = -20;
            var layer = obj.AddComponent<ParallaxLayer>();
            layer.originX = position.x;
            layer.factor = factor;
            parallaxLayers.Add(layer);
        }

        private void CreateCircle(string name, Vector2 position, Vector2 size, Color color, int order)
        {
            var obj = new GameObject(name);
            obj.transform.position = new Vector3(position.x, position.y, 4);
            obj.transform.localScale = new Vector3(size.x, size.y, 1);
            var renderer = obj.AddComponent<SpriteRenderer>();
            renderer.sprite = MakeShapeSprite(ShapeKind.Circle, color);
            renderer.sortingOrder = order;
        }

        private void CreateCloud(Vector2 position)
        {
            Color cloud = currentLevel == 2 ? new Color(.88f,.96f,1f,.9f) : new Color(1f,1f,1f,.88f);
            CreateCircle("Cloud", position, new Vector2(2.4f,.75f), cloud, -5);
            CreateCircle("Cloud Puff", position + new Vector2(-.55f,.22f), new Vector2(1.05f,.85f), cloud, -5);
            CreateCircle("Cloud Puff", position + new Vector2(.45f,.25f), new Vector2(1.2f,.95f), cloud, -5);
        }

        private void CreateTree(float x, float y, Color leaves)
        {
            if (barkSprite == null) barkSprite = MakeBarkSprite();
            if (foliageSprite == null) foliageSprite = MakeFoliageSprite();
            CreateDecorSprite("Tree Trunk", new Vector2(x,y+.65f), new Vector2(.42f,1.65f), barkSprite, -3);
            CreateDecorSprite("Tree Crown Back", new Vector2(x+.18f,y+1.65f), new Vector2(2.15f,2.05f), foliageSprite, -2, leaves * .78f);
            CreateDecorSprite("Tree Crown", new Vector2(x-.38f,y+1.95f), new Vector2(1.8f,1.85f), foliageSprite, -1, leaves);
            CreateDecorSprite("Tree Crown Light", new Vector2(x-.58f,y+2.12f), new Vector2(.85f,.75f), foliageSprite, 0, Color.Lerp(leaves,Color.white,.22f));
        }

        private void CreateIcePine(float x, float y)
        {
            if (barkSprite == null) barkSprite = MakeBarkSprite();
            CreateDecorSprite("Ice Pine Trunk", new Vector2(x,y+.65f), new Vector2(.25f,1.5f), barkSprite, -3, new Color(.55f,.68f,.78f));
            CreateTriangle("Ice Pine Lower", new Vector2(x,y+1.25f), new Vector2(1.85f,2.15f), new Color(.52f,.78f,.88f), -2);
            CreateTriangle("Ice Pine Upper", new Vector2(x,y+2.0f), new Vector2(1.35f,1.8f), new Color(.83f,.96f,1f), -1);
            CreateTriangle("Ice Pine Snow", new Vector2(x-.08f,y+2.25f), new Vector2(.8f,1.15f), Color.white, 0);
        }

        private void CreateRockSpire(float x, float y, Color color)
        {
            CreateTriangle("Lava Rock", new Vector2(x,y+1.1f), new Vector2(1.6f,2.7f), color, -2);
            CreateCircle("Lava Ember", new Vector2(x+.25f,y+2.1f), new Vector2(.25f,.25f), new Color(1f,.62f,.12f), -1);
        }

        private void CreateDecorSprite(string name, Vector2 position, Vector2 size, Sprite sprite, int order, Color? tint = null)
        {
            var obj = new GameObject(name);
            obj.transform.position = new Vector3(position.x,position.y,3);
            obj.transform.localScale = new Vector3(size.x,size.y,1);
            var renderer = obj.AddComponent<SpriteRenderer>();
            renderer.sprite = sprite;
            renderer.color = tint.HasValue ? tint.Value : Color.white;
            renderer.sortingOrder = order;
        }

        private Sprite MakeFoliageSprite()
        {
            const int side = 64;
            var texture = new Texture2D(side,side,TextureFormat.RGBA32,false);
            var pixels = new Color[side*side];
            for (int y=0;y<side;y++)
            for (int x=0;x<side;x++)
            {
                float nx=(x-31.5f)/29f, ny=(y-31.5f)/29f;
                float d=nx*nx+ny*ny;
                Color col=new Color(0,0,0,0);
                if(d<1f)
                {
                    float light=Mathf.Clamp01(.78f + .2f*ny - .12f*nx + .05f*Mathf.Sin(x*.48f+y*.31f));
                    col=new Color(light,light,light,1f);
                    if(d>.86f) col*=.72f;
                    if(y>39 && x>12 && x<47) col=Color.Lerp(col,Color.white,.28f);
                    if((x*17+y*29)%113<3) col*=.72f;
                }
                pixels[y*side+x]=col;
            }
            texture.SetPixels(pixels); texture.filterMode=FilterMode.Bilinear; texture.Apply();
            return Sprite.Create(texture,new Rect(0,0,side,side),new Vector2(.5f,.5f),64);
        }

        private Sprite MakeBarkSprite()
        {
            const int width=32,height=64;
            var texture=new Texture2D(width,height,TextureFormat.RGBA32,false);
            var pixels=new Color[width*height];
            for(int y=0;y<height;y++)
            for(int x=0;x<width;x++)
            {
                float grain=Mathf.Sin(x*.8f+y*.13f)*.08f;
                Color col=new Color(.34f+grain,.19f+grain*.5f,.09f,1f);
                if(x<3 || x>28) col*=.62f;
                if((x+y*3)%19<2) col=Color.Lerp(col,new Color(.72f,.46f,.22f),.35f);
                pixels[y*width+x]=col;
            }
            texture.SetPixels(pixels); texture.filterMode=FilterMode.Bilinear; texture.Apply();
            return Sprite.Create(texture,new Rect(0,0,width,height),new Vector2(.5f,.5f),64);
        }

        private Sprite MakeEnemySprite()
        {
            const int width=48,height=40;
            var texture=new Texture2D(width,height,TextureFormat.RGBA32,false);
            var pixels=new Color[width*height];
            Color outline=new Color(.16f,.07f,.10f);
            Color body=new Color(.78f,.16f,.20f);
            Color light=new Color(1f,.38f,.31f);
            for(int y=0;y<height;y++)
            for(int x=0;x<width;x++)
            {
                float nx=(x-23.5f)/21f, ny=(y-18f)/17f;
                float d=nx*nx+ny*ny;
                Color col=new Color(0,0,0,0);
                if(d<1.12f)
                {
                    col=d>.88f?outline:Color.Lerp(body,light,Mathf.Clamp01(.45f+ny*.38f-nx*.18f));
                    if(y<8 && x>7 && x<40) col=outline;
                }
                // eyes and little glints
                if((x>=13&&x<=17&&y>=20&&y<=26)||(x>=30&&x<=34&&y>=20&&y<=26)) col=Color.white;
                if((x==15||x==32)&&y>=21&&y<=24) col=outline;
                if((x==14||x==31)&&y==25) col=Color.white;
                if(y>=3&&y<=6&&((x>=8&&x<=17)||(x>=30&&x<=39))) col=outline;
                pixels[y*width+x]=col;
            }
            texture.SetPixels(pixels); texture.filterMode=FilterMode.Bilinear; texture.Apply();
            return Sprite.Create(texture,new Rect(0,0,width,height),new Vector2(.5f,.15f),32);
        }

        private void CreateDecorRect(string name, Vector2 position, Vector2 size, Color color, int order)
        {
            var obj = new GameObject(name);
            obj.transform.position = new Vector3(position.x,position.y,3);
            obj.transform.localScale = new Vector3(size.x,size.y,1);
            var renderer = obj.AddComponent<SpriteRenderer>();
            renderer.sprite = MakeSprite(color);
            renderer.sortingOrder = order;
        }

        private void CreateTriangle(string name, Vector2 position, Vector2 size, Color color, int order)
        {
            var obj = new GameObject(name);
            obj.transform.position = new Vector3(position.x,position.y,3);
            obj.transform.localScale = new Vector3(size.x,size.y,1);
            var renderer = obj.AddComponent<SpriteRenderer>();
            renderer.sprite = MakeShapeSprite(ShapeKind.Mountains,color);
            renderer.sortingOrder = order;
        }

        private Sprite MakeShapeSprite(ShapeKind shape, Color color)
        {
            const int side = 64;
            var texture = new Texture2D(side,side,TextureFormat.RGBA32,false);
            var pixels = new Color[side*side];
            for (int y=0;y<side;y++)
            for (int x=0;x<side;x++)
            {
                bool inside = false;
                float nx = (x + .5f) / side;
                float ny = (y + .5f) / side;
                if (shape == ShapeKind.Circle)
                {
                    float dx = (nx-.5f)*2f, dy = (ny-.5f)*2f;
                    inside = dx*dx + dy*dy <= 1f;
                }
                else if (shape == ShapeKind.Mountains)
                    inside = ny <= 1f - Mathf.Abs(nx-.5f)*1.9f;
                else
                    inside = ny <= .72f + .18f*Mathf.Sin(nx*10f);
                pixels[y*side+x] = inside ? color : new Color(0,0,0,0);
            }
            texture.SetPixels(pixels);
            texture.filterMode = FilterMode.Point;
            texture.Apply();
            return Sprite.Create(texture,new Rect(0,0,side,side),new Vector2(.5f,.5f),64);
        }
        private void ResetPlayer(){player.position=checkpointPosition;playerBody.velocity=Vector2.zero;grounded=false;horizontal=0;touchAxis=0;}

        private Sprite MakeSprite(Color color)
        {
            var texture=new Texture2D(16,16,TextureFormat.RGBA32,false);var pixels=new Color[256];
            for(int i=0;i<pixels.Length;i++) pixels[i]=color;
            texture.SetPixels(pixels);texture.Apply();texture.filterMode=FilterMode.Point;
            return Sprite.Create(texture,new Rect(0,0,16,16),new Vector2(.5f,.5f),16);
        }

        private Sprite MakePlayerSprite(int frame)
        {
            const int width = 48, height = 64;
            var texture = new Texture2D(width,height,TextureFormat.RGBA32,false);
            var pixels = new Color[width*height];
            for(int i=0;i<pixels.Length;i++) pixels[i]=new Color(0,0,0,0);

            Color outline=new Color(.12f,.075f,.09f);
            Color skin=new Color(1f,.68f,.43f);
            Color skinLight=new Color(1f,.82f,.62f);
            Color hair=new Color(.20f,.105f,.065f);
            Color shirt=new Color(.10f,.34f,.82f);
            Color shirtLight=new Color(.32f,.61f,1f);
            Color pants=new Color(.12f,.17f,.29f);
            Color shoe=new Color(.91f,.23f,.12f);
            Color shoeLight=new Color(1f,.52f,.24f);

            System.Action<float,float,float,float,Color> ellipse=(cx,cy,rx,ry,color)=>
            {
                int minX=Mathf.Max(0,Mathf.FloorToInt(cx-rx-1));
                int maxX=Mathf.Min(width-1,Mathf.CeilToInt(cx+rx+1));
                int minY=Mathf.Max(0,Mathf.FloorToInt(cy-ry-1));
                int maxY=Mathf.Min(height-1,Mathf.CeilToInt(cy+ry+1));
                for(int y=minY;y<=maxY;y++)
                for(int x=minX;x<=maxX;x++)
                {
                    float dx=(x+.5f-cx)/rx, dy=(y+.5f-cy)/ry;
                    float d=dx*dx+dy*dy;
                    if(d<=1f) pixels[y*width+x]=color;
                }
            };
            System.Action<int,int,int,int,Color> rect=(x0,y0,x1,y1,color)=>
            {
                for(int y=Mathf.Max(0,y0);y<=Mathf.Min(height-1,y1);y++)
                for(int x=Mathf.Max(0,x0);x<=Mathf.Min(width-1,x1);x++)
                    pixels[y*width+x]=color;
            };

            // Feet and legs change pose between idle, run and jump frames.
            float stride=frame==1?3f:frame==2?-3f:0f;
            if(frame==3) stride=1.5f;
            ellipse(17+stride,7,9,5,outline);
            ellipse(32-stride,7,9,5,outline);
            ellipse(17+stride,8,7.5f,3.7f,shoe);
            ellipse(32-stride,8,7.5f,3.7f,shoe);
            ellipse(18+stride,9,4.5f,1.3f,shoeLight);
            ellipse(33-stride,9,4.5f,1.3f,shoeLight);
            ellipse(18,17+stride*.25f,5.8f,11,outline);
            ellipse(30,17-stride*.25f,5.8f,11,outline);
            ellipse(18,18+stride*.25f,4.1f,9.2f,pants);
            ellipse(30,18-stride*.25f,4.1f,9.2f,pants);
            rect(16,20,32,23,pants);

            // Arms behind the torso.
            float armSwing=frame==1?5f:frame==2?-5f:frame==3?3f:0f;
            ellipse(9,37+armSwing,5.5f,12,outline);
            ellipse(39,37-armSwing,5.5f,12,outline);
            ellipse(9,37+armSwing,3.7f,10,skin);
            ellipse(39,37-armSwing,3.7f,10,skin);
            ellipse(9,27+armSwing,4.5f,4.5f,skinLight);
            ellipse(39,27-armSwing,4.5f,4.5f,skinLight);

            // Rounded jacket with shaded side and chest highlight.
            ellipse(24,35,15,17,outline);
            ellipse(24,36,12.8f,15,shirt);
            ellipse(20,42,6.5f,7.5f,shirtLight);
            ellipse(29,33,5.5f,10,new Color(.07f,.23f,.62f));
            rect(21,23,27,26,outline);
            ellipse(24,24,3.5f,3f,new Color(.95f,.75f,.25f));

            // Neck and face.
            rect(19,47,29,53,outline);
            rect(21,47,27,53,skin);
            ellipse(24,54,12,11,outline);
            ellipse(24,55,10,9.2f,skin);
            ellipse(20,57,3.2f,3.2f,skinLight);
            // Hair cap and side locks.
            ellipse(24,61,11,5.5f,hair);
            ellipse(14,56,3.5f,7f,hair);
            ellipse(34,56,3.5f,7f,hair);
            ellipse(19,62,5,2.2f,new Color(.34f,.20f,.12f));
            // Eyes, brows and smile.
            rect(18,54,21,57,outline);
            rect(27,54,30,57,outline);
            rect(19,56,20,57,Color.white);
            rect(28,56,29,57,Color.white);
            rect(19,59,22,60,hair);
            rect(27,59,30,60,hair);
            rect(22,50,26,51,new Color(.68f,.24f,.20f));

            texture.SetPixels(pixels);
            texture.filterMode=FilterMode.Bilinear;
            texture.wrapMode=TextureWrapMode.Clamp;
            texture.Apply();
            return Sprite.Create(texture,new Rect(0,0,width,height),new Vector2(.5f,.08f),48);
        }

        private void UpdatePlayerAnimation()
        {
            if (playerSprite == null || playerFrames == null) return;
            if (horizontal < -.01f) playerSprite.flipX = true;
            else if (horizontal > .01f) playerSprite.flipX = false;

            int frame;
            if (!grounded || (playerBody != null && Mathf.Abs(playerBody.velocity.y) > .8f))
                frame = 3;
            else if (Mathf.Abs(horizontal) > .08f)
            {
                animationClock += Time.deltaTime * 10f;
                frame = (Mathf.FloorToInt(animationClock) % 2) + 1;
            }
            else
            {
                animationClock = 0;
                frame = 0;
            }
            playerSprite.sprite = playerFrames[frame];
        }

        public void SetGrounded(bool value){grounded=value;}
    }

    public sealed class ParallaxLayer : MonoBehaviour
    {
        public float originX;
        public float factor = .3f;
        public void UpdatePosition(float cameraX)
        {
            var p = transform.position;
            p.x = originX + cameraX * factor;
            transform.position = p;
        }
    }

    public sealed class EnemyVisual : MonoBehaviour
    {
        private Vector3 baseScale;
        private float phase;
        private void Start(){baseScale=transform.localScale;phase=transform.position.x*.61f;}
        private void Update()
        {
            float pulse=1f+Mathf.Sin(Time.time*5f+phase)*.035f;
            transform.localScale=new Vector3(baseScale.x*pulse,baseScale.y*(2f-pulse),baseScale.z);
        }
    }

    public sealed class CoinFloat : MonoBehaviour
    {
        private Vector3 startPosition;
        private float phase;
        private void Start()
        {
            startPosition = transform.position;
            phase = startPosition.x * .73f;
        }
        private void Update()
        {
            var p = startPosition;
            p.y += Mathf.Sin(Time.time * 2.4f + phase) * .12f;
            transform.position = p;
            transform.Rotate(0, 0, 55f * Time.deltaTime);
        }
    }

    public sealed class CoinPickup : MonoBehaviour
    {
        public AdventureGame game;
        private void OnTriggerEnter2D(Collider2D other){if(other.GetComponent<Rigidbody2D>()!=null)game.CollectCoin(gameObject);}
    }

    public sealed class FinishTrigger : MonoBehaviour
    {
        public AdventureGame game;
        private void OnTriggerEnter2D(Collider2D other){if(other.GetComponent<Rigidbody2D>()!=null)game.Finish();}
    }

    public sealed class EnemyPatrol : MonoBehaviour
    {
        public AdventureGame game;
        public Vector2 origin;
        public float distance = 2f;
        public float speed = 1.5f;
        private int direction = 1;
        private void Update()
        {
            if (game == null) return;
            var p = transform.position;
            p.x += direction * speed * Time.deltaTime;
            if (p.x > origin.x + distance) { p.x = origin.x + distance; direction = -1; }
            if (p.x < origin.x - distance) { p.x = origin.x - distance; direction = 1; }
            transform.position = p;
        }
        private void OnTriggerEnter2D(Collider2D other)
        {
            if (other.GetComponent<Rigidbody2D>() != null) game.HitEnemy();
        }
    }

    public sealed class CheckpointTrigger : MonoBehaviour
    {
        public AdventureGame game;
        private bool activated;
        private void OnTriggerEnter2D(Collider2D other)
        {
            if (activated || other.GetComponent<Rigidbody2D>() == null) return;
            activated = true;
            game.ReachCheckpoint();
            var sprite = GetComponent<SpriteRenderer>();
            if (sprite != null) sprite.color = new Color(.2f, 1f, .45f);
        }
    }

    public sealed class GroundCheck : MonoBehaviour
    {
        public AdventureGame owner;
        private void OnTriggerEnter2D(Collider2D other){if(other.GetComponent<Collider2D>()!=null)owner.SetGrounded(true);}
        private void OnTriggerExit2D(Collider2D other){if(other.GetComponent<Collider2D>()!=null)owner.SetGrounded(false);}
    }
}
