using UnityEngine;

namespace TataGame.Core
{
    [CreateAssetMenu(menuName = "Tata Game/Game Definition", fileName = "GameDefinition")]
    public sealed class GameDefinition : ScriptableObject
    {
        [SerializeField] private string gameId;
        [SerializeField] private string displayName;
        [TextArea(2, 4)] [SerializeField] private string description;
        [SerializeField] private string sceneName;
        [SerializeField] private Sprite cover;
        [SerializeField] private Color accentColor = new Color(0.15f, 0.55f, 0.95f);

        public string GameId => gameId;
        public string DisplayName => displayName;
        public string Description => description;
        public string SceneName => sceneName;
        public Sprite Cover => cover;
        public Color AccentColor => accentColor;
    }
}
