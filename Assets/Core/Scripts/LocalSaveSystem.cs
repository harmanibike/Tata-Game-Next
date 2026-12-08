using System;
using System.IO;
using UnityEngine;

namespace TataGame.Core
{
    [Serializable]
    public sealed class PlayerSaveData
    {
        public int totalStars;
        public string lastPlayedGameId = string.Empty;
        public float musicVolume = 0.8f;
        public float sfxVolume = 0.8f;
    }

    public static class LocalSaveSystem
    {
        private const string FileName = "tata-game-save.json";
        private static string SavePath => Path.Combine(Application.persistentDataPath, FileName);

        public static PlayerSaveData Load()
        {
            try
            {
                if (!File.Exists(SavePath)) return new PlayerSaveData();
                var json = File.ReadAllText(SavePath);
                return JsonUtility.FromJson<PlayerSaveData>(json) ?? new PlayerSaveData();
            }
            catch (Exception exception)
            {
                Debug.LogWarning($"Tata Game save could not be loaded: {exception.Message}");
                return new PlayerSaveData();
            }
        }

        public static void Save(PlayerSaveData data)
        {
            if (data == null) throw new ArgumentNullException(nameof(data));
            try
            {
                var json = JsonUtility.ToJson(data, true);
                var temporaryPath = SavePath + ".tmp";
                File.WriteAllText(temporaryPath, json);
                if (File.Exists(SavePath)) File.Delete(SavePath);
                File.Move(temporaryPath, SavePath);
            }
            catch (Exception exception)
            {
                Debug.LogError($"Tata Game save failed: {exception.Message}");
            }
        }
    }
}
