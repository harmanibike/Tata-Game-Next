using System.Collections.Generic;
using UnityEngine;
using UnityEngine.SceneManagement;
using UnityEngine.UI;

namespace TataGame.Launcher
{
    public sealed class LauncherBootstrap : MonoBehaviour
    {
        private readonly Color background = new Color(0.035f, 0.055f, 0.10f);
        private readonly Color panel = new Color(0.075f, 0.105f, 0.17f);
        private readonly Color muted = new Color(0.65f, 0.72f, 0.83f);
        private Font font;

        private sealed class GameCard
        {
            public string title;
            public string genre;
            public string scene;
            public Color color;
        }

        private readonly List<GameCard> games = new List<GameCard>
        {
            new GameCard { title = "SUPER PIXEL\nADVENTURE", genre = "ADVENTURE  •  2D", scene = "Game_Adventure", color = new Color(.18f,.48f,.78f) },
            new GameCard { title = "GALAXY\nWAR", genre = "ARCADE  •  SHOOTER", scene = "Game_GalaxyWar", color = new Color(.35f,.24f,.68f) },
            new GameCard { title = "TURBO\nRACE", genre = "RACING  •  ARCADE", scene = "Game_Racing", color = new Color(.78f,.32f,.16f) },
            new GameCard { title = "TATA\nFIGHTER", genre = "FIGHTING  •  VERSUS", scene = "Game_Fighting", color = new Color(.72f,.20f,.30f) },
            new GameCard { title = "TATA\nSOCCER", genre = "SPORTS  •  FOOTBALL", scene = "Game_Soccer", color = new Color(.16f,.52f,.36f) },
            new GameCard { title = "TATA\nPUZZLE", genre = "CASUAL  •  PUZZLE", scene = "Game_Puzzle", color = new Color(.18f,.48f,.55f) }
        };

        private void Awake()
        {
            Screen.orientation = ScreenOrientation.LandscapeLeft;
            Screen.sleepTimeout = SleepTimeout.NeverSleep;
            font = Resources.GetBuiltinResource<Font>("LegacyRuntime.ttf");
            Build();
        }

        private void Build()
        {
            var canvasObject = new GameObject("TataGameCanvas", typeof(Canvas), typeof(CanvasScaler), typeof(GraphicRaycaster));
            var canvas = canvasObject.GetComponent<Canvas>();
            canvas.renderMode = RenderMode.ScreenSpaceOverlay;
            var scaler = canvasObject.GetComponent<CanvasScaler>();
            scaler.uiScaleMode = CanvasScaler.ScaleMode.ScaleWithScreenSize;
            scaler.referenceResolution = new Vector2(1920, 1080);
            scaler.matchWidthOrHeight = 0.5f;

            var bg = Panel(canvasObject.transform, "Background", background);
            Stretch(bg.rectTransform);

            var top = Panel(canvasObject.transform, "TopBar", panel);
            Place(top.rectTransform, new Vector2(0, 1), new Vector2(1, 1), new Vector2(0, 1), new Vector2(0, -112), new Vector2(0, 112));
            Label(top.transform, "TATA GAME", 42, Color.white, TextAnchor.MiddleLeft, new Vector2(52, 0), new Vector2(500, 100), FontStyle.Bold);
            Label(top.transform, "YOUR PLAY COLLECTION", 19, muted, TextAnchor.MiddleRight, new Vector2(-330, 0), new Vector2(560, 90), FontStyle.Normal);

            Label(canvasObject.transform, "PICK YOUR NEXT GAME", 34, Color.white, TextAnchor.MiddleLeft, new Vector2(70, -170), new Vector2(850, 70), FontStyle.Bold);
            Label(canvasObject.transform, "All games included  •  Play offline  •  Controller ready", 19, muted, TextAnchor.MiddleLeft, new Vector2(72, -220), new Vector2(900, 48), FontStyle.Normal);

            var row = new GameObject("GameCards", typeof(RectTransform)).GetComponent<RectTransform>();
            row.SetParent(canvasObject.transform, false);
            Place(row, new Vector2(0, .18f), new Vector2(1, .72f), new Vector2(.5f, .5f), new Vector2(0, 0), new Vector2(-120, 0));
            var layout = row.gameObject.AddComponent<HorizontalLayoutGroup>();
            layout.spacing = 22;
            layout.padding = new RectOffset(60, 60, 18, 18);
            layout.childAlignment = TextAnchor.MiddleCenter;
            layout.childControlWidth = true;
            layout.childControlHeight = true;
            layout.childForceExpandWidth = true;
            layout.childForceExpandHeight = true;

            foreach (var game in games) CreateCard(row, game);

            var footer = Label(canvasObject.transform, "SELECT A GAME TO PLAY", 18, muted, TextAnchor.MiddleLeft, new Vector2(72, 45), new Vector2(650, 50), FontStyle.Bold);
            footer.rectTransform.anchorMin = new Vector2(0, 0);
            footer.rectTransform.anchorMax = new Vector2(0, 0);
            var version = Label(canvasObject.transform, "TATA GAME  /  ANDROID", 16, muted, TextAnchor.MiddleRight, new Vector2(-65, 45), new Vector2(500, 50), FontStyle.Normal);
            version.rectTransform.anchorMin = new Vector2(1, 0);
            version.rectTransform.anchorMax = new Vector2(1, 0);
        }

        private void CreateCard(RectTransform parent, GameCard game)
        {
            var buttonObject = new GameObject(game.title.Replace("\n", "") + "Card", typeof(RectTransform), typeof(Image), typeof(Button), typeof(VerticalLayoutGroup));
            buttonObject.transform.SetParent(parent, false);
            var image = buttonObject.GetComponent<Image>();
            image.color = panel;
            var button = buttonObject.GetComponent<Button>();
            var colors = button.colors;
            colors.normalColor = Color.white;
            colors.highlightedColor = new Color(1f, 1f, 1f, .88f);
            colors.pressedColor = new Color(.75f, .82f, .95f, 1f);
            button.colors = colors;
            var layout = buttonObject.GetComponent<VerticalLayoutGroup>();
            layout.padding = new RectOffset(20, 20, 22, 20);
            layout.spacing = 12;
            layout.childAlignment = TextAnchor.MiddleLeft;
            layout.childControlWidth = true;
            layout.childControlHeight = false;
            layout.childForceExpandWidth = true;
            layout.childForceExpandHeight = false;

            var art = Panel(buttonObject.transform, "Artwork", game.color);
            art.rectTransform.sizeDelta = new Vector2(0, 210);
            Label(art.transform, "T", 78, new Color(1,1,1,.9f), TextAnchor.MiddleCenter, Vector2.zero, Vector2.zero, FontStyle.Bold, true);
            var title = Label(buttonObject.transform, game.title, 25, Color.white, TextAnchor.MiddleLeft, Vector2.zero, new Vector2(0, 80), FontStyle.Bold);
            title.rectTransform.sizeDelta = new Vector2(0, 78);
            var genre = Label(buttonObject.transform, game.genre, 13, muted, TextAnchor.MiddleLeft, Vector2.zero, new Vector2(0, 30), FontStyle.Bold);
            genre.rectTransform.sizeDelta = new Vector2(0, 28);
            button.onClick.AddListener(() => Launch(game));
        }

        private void Launch(GameCard game)
        {
            if (Application.CanStreamedLevelBeLoaded(game.scene)) SceneManager.LoadScene(game.scene);
            else Debug.Log($"{game.title.Replace("\n", " ")} is planned but its scene has not been added to Build Settings yet.");
        }

        private Image Panel(Transform parent, string name, Color color)
        {
            var go = new GameObject(name, typeof(RectTransform), typeof(Image));
            go.transform.SetParent(parent, false);
            var image = go.GetComponent<Image>();
            image.color = color;
            return image;
        }

        private Text Label(Transform parent, string value, int size, Color color, TextAnchor anchor, Vector2 position, Vector2 dimensions, FontStyle style, bool stretch = false)
        {
            var go = new GameObject("Text_" + value.Replace("\n", " "), typeof(RectTransform), typeof(Text));
            go.transform.SetParent(parent, false);
            var rect = go.GetComponent<RectTransform>();
            if (stretch) Stretch(rect); else Place(rect, new Vector2(0, .5f), new Vector2(0, .5f), new Vector2(0, .5f), position, dimensions);
            var text = go.GetComponent<Text>();
            text.font = font;
            text.text = value;
            text.fontSize = size;
            text.color = color;
            text.alignment = anchor;
            text.fontStyle = style;
            text.horizontalOverflow = HorizontalWrapMode.Wrap;
            text.verticalOverflow = VerticalWrapMode.Overflow;
            return text;
        }

        private static void Stretch(RectTransform rect)
        {
            rect.anchorMin = Vector2.zero;
            rect.anchorMax = Vector2.one;
            rect.offsetMin = Vector2.zero;
            rect.offsetMax = Vector2.zero;
        }

        private static void Place(RectTransform rect, Vector2 min, Vector2 max, Vector2 pivot, Vector2 position, Vector2 size)
        {
            rect.anchorMin = min;
            rect.anchorMax = max;
            rect.pivot = pivot;
            rect.anchoredPosition = position;
            rect.sizeDelta = size;
        }
    }
}
