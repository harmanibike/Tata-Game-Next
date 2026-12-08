using UnityEngine;
using UnityEngine.SceneManagement;

namespace TataGame.Core
{
    public static class GameSceneRouter
    {
        public static void Launch(GameDefinition game)
        {
            if (game == null || string.IsNullOrWhiteSpace(game.SceneName))
            {
                Debug.LogError("Cannot launch game: GameDefinition or scene name is missing.");
                return;
            }

            var save = LocalSaveSystem.Load();
            save.lastPlayedGameId = game.GameId;
            LocalSaveSystem.Save(save);
            SceneManager.LoadScene(game.SceneName);
        }
    }
}
