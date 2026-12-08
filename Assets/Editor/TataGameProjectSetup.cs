using System.IO;
using TataGame.Launcher;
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

            var settings = AssetDatabase.LoadAssetAtPath<EditorBuildSettingsScene[]>("ProjectSettings/EditorBuildSettings.asset");
            EditorBuildSettings.scenes = new[] { new EditorBuildSettingsScene("Assets/Scenes/Launcher.unity", true) };
            AssetDatabase.SaveAssets();
            Debug.Log("Tata Game launcher scene created. Add each game scene to Build Settings as it is implemented.");
        }
    }
}
