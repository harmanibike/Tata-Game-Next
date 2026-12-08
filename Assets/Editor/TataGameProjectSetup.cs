using System.IO;
using TataGame.Launcher;
using TataGame.Games.Adventure;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.EventSystems;
using UnityEngine.SceneManagement;

namespace TataGame.Editor
{
    public static class TataGameProjectSetup
    {
        [MenuItem("Tata Game/Setup/Create Launcher Scene")]
        public static void CreateLauncherScene()
        {
            Directory.CreateDirectory("Assets/Scenes");
            var scene = EditorSceneManager.NewScene(NewSceneSetup.EmptyScene, NewSceneMode.Single);
            var launcher = new GameObject("LauncherRoot");
            launcher.AddComponent<LauncherBootstrap>();
            var eventSystem = new GameObject("EventSystem", typeof(EventSystem), typeof(StandaloneInputModule));
            EditorSceneManager.SaveScene(scene, "Assets/Scenes/Launcher.unity");

            EditorBuildSettings.scenes = new[] { new EditorBuildSettingsScene("Assets/Scenes/Launcher.unity", true) };
            AssetDatabase.SaveAssets();
            Debug.Log("Tata Game launcher scene created. Add each game scene to Build Settings as it is implemented.");
        }

        [MenuItem("Tata Game/Setup/Create Adventure Scene")]
        public static void CreateAdventureScene()
        {
            Directory.CreateDirectory("Assets/Scenes");
            var scene = EditorSceneManager.NewScene(NewSceneSetup.EmptyScene, NewSceneMode.Single);
            var root = new GameObject("AdventureGameRoot");
            root.AddComponent<AdventureGame>();
            var eventSystem = new GameObject("EventSystem", typeof(EventSystem), typeof(StandaloneInputModule));
            EditorSceneManager.SaveScene(scene, "Assets/Scenes/Game_Adventure.unity");

            var scenes = new System.Collections.Generic.List<EditorBuildSettingsScene>(EditorBuildSettings.scenes);
            if (!scenes.Exists(item => item.path == "Assets/Scenes/Launcher.unity"))
                scenes.Insert(0, new EditorBuildSettingsScene("Assets/Scenes/Launcher.unity", true));
            if (!scenes.Exists(item => item.path == "Assets/Scenes/Game_Adventure.unity"))
                scenes.Add(new EditorBuildSettingsScene("Assets/Scenes/Game_Adventure.unity", true));
            EditorBuildSettings.scenes = scenes.ToArray();
            AssetDatabase.SaveAssets();
            Debug.Log("Super Pixel Adventure scene created and added to Build Settings.");
        }
    }
}
