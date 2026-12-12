// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

package io.flutter.plugins.imagepicker;

import static org.hamcrest.MatcherAssert.assertThat;
import static org.hamcrest.core.IsEqual.equalTo;
import static org.junit.Assert.assertFalse;
import static org.junit.Assert.assertNotNull;
import static org.junit.Assert.assertTrue;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.mockStatic;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.when;

import android.content.Context;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import androidx.core.util.SizeFCompat;
import java.io.File;
import java.io.IOException;
import java.nio.file.Files;
import java.util.List;
import org.junit.After;
import org.junit.Before;
import org.junit.Test;
import org.junit.rules.TemporaryFolder;
import org.junit.runner.RunWith;
import org.mockito.ArgumentCaptor;
import org.mockito.MockedStatic;
import org.mockito.Mockito;
import org.mockito.MockitoAnnotations;
import org.robolectric.RobolectricTestRunner;

// RobolectricTestRunner always creates a default mock bitmap when reading from file. So we cannot
// actually test the scaling.
// But we can still test whether the original or scaled file is created.
@RunWith(RobolectricTestRunner.class)
public class ImageResizerTest {
  ImageResizer resizer;
  Context mockContext;
  File imageFile;
  File svgImageFile;
  File tallJPG;
  File wideJPG;
  File externalDirectory;
  Bitmap originalImageBitmap;

  AutoCloseable mockCloseable;

  @Before
  public void setUp() throws IOException {
    mockCloseable = MockitoAnnotations.openMocks(this);
    imageFile = new File(getClass().getClassLoader().getResource("pngImage.png").getFile());
    svgImageFile = new File(getClass().getClassLoader().getResource("flutter_image.svg").getFile());
    // tallJPG has height 7px and width 4px.
    tallJPG = new File(getClass().getClassLoader().getResource("jpgImageTall.jpg").getFile());
    // wideJPG has height 7px and width 12px.
    wideJPG = new File(getClass().getClassLoader().getResource("jpgImageWide.jpg").getFile());
    originalImageBitmap = BitmapFactory.decodeFile(imageFile.getPath());
    TemporaryFolder temporaryFolder = new TemporaryFolder();
    temporaryFolder.create();
    externalDirectory = temporaryFolder.newFolder("image_picker_testing_path");
    mockContext = mock(Context.class);
    when(mockContext.getCacheDir()).thenReturn(externalDirectory);
    resizer = new ImageResizer(mockContext, new ExifDataCopier());
  }

  @After
  public void tearDown() throws Exception {
    mockCloseable.close();
  }

  @Test
  public void onResizeImageIfNeeded_whenFormatChanges_namesFileWithEncodedExtension()
      throws IOException {
    // Decoding reads the content, so JPEG data in a .heic file stands in for a HEIC photo, which is
    // also encoded as JPEG when it is resized.
    File heicFile = new File(externalDirectory, "photo.heic");
    Files.copy(tallJPG.toPath(), heicFile.toPath());

    String outputFile =
        resizer.resizeImageIfNeeded(
            heicFile.getPath(), /* maxWidth */ 2.0, /* maxHeight */ null, /* imageQuality */ 100);

    assertThat(outputFile, equalTo(externalDirectory.getPath() + "/scaled_photo.jpg"));
    assertIsJPEG(outputFile);
  }

  private static void assertIsJPEG(String path) throws IOException {
    byte[] bytes = Files.readAllBytes(new File(path).toPath());
    assertTrue("Expected JPEG data in " + path, bytes.length > 2);
    assertThat(bytes[0], equalTo((byte) 0xFF));
    assertThat(bytes[1], equalTo((byte) 0xD8));
  }

  @Test
  public void nameWithEncodedExtension_replacesExtensionThatDoesNotMatchJPEG() {
    assertThat(
        ImageResizer.nameWithEncodedExtension("/scaled_photo.heic", false),
        equalTo("/scaled_photo.jpg"));
    assertThat(
        ImageResizer.nameWithEncodedExtension("/scaled_photo.HEIF", false),
        equalTo("/scaled_photo.jpg"));
    assertThat(
        ImageResizer.nameWithEncodedExtension("/scaled_photo.webp", false),
        equalTo("/scaled_photo.jpg"));
    assertThat(
        ImageResizer.nameWithEncodedExtension("/scaled_photo.png", false),
        equalTo("/scaled_photo.jpg"));
  }

  @Test
  public void nameWithEncodedExtension_keepsJPEGExtensions() {
    assertThat(
        ImageResizer.nameWithEncodedExtension("/scaled_photo.jpg", false),
        equalTo("/scaled_photo.jpg"));
    assertThat(
        ImageResizer.nameWithEncodedExtension("/scaled_photo.JPEG", false),
        equalTo("/scaled_photo.JPEG"));
  }

  @Test
  public void nameWithEncodedExtension_replacesExtensionThatDoesNotMatchPNG() {
    assertThat(
        ImageResizer.nameWithEncodedExtension("/scaled_photo.webp", true),
        equalTo("/scaled_photo.png"));
    assertThat(
        ImageResizer.nameWithEncodedExtension("/scaled_photo.png", true),
        equalTo("/scaled_photo.png"));
  }

  @Test
  public void nameWithEncodedExtension_addsExtensionWhenThereIsNone() {
    assertThat(
        ImageResizer.nameWithEncodedExtension("/scaled_photo", false),
        equalTo("/scaled_photo.jpg"));
  }

  @Test
  public void onResizeImageIfNeeded_whenQualityIsMax_shouldNotResize_returnTheUnscaledFile() {
    String outputFile =
        resizer.resizeImageIfNeeded(imageFile.getPath(), null, null, /* imageQuality */ 100);
    assertThat(outputFile, equalTo(imageFile.getPath()));
  }

  @Test
  public void onResizeImageIfNeeded_whenQualityIsNotMax_shouldResize_returnResizedFile()
      throws IOException {
    String outputFile =
        resizer.resizeImageIfNeeded(imageFile.getPath(), null, null, /* imageQuality */ 50);
    // The opaque test PNG decodes without alpha, so it is encoded as JPEG.
    assertThat(outputFile, equalTo(externalDirectory.getPath() + "/scaled_pngImage.jpg"));
    assertIsJPEG(outputFile);
  }

  @Test
  public void onResizeImageIfNeeded_whenWidthIsNotNull_shouldResize_returnResizedFile()
      throws IOException {
    String outputFile =
        resizer.resizeImageIfNeeded(
            imageFile.getPath(), /* maxWidth */ 50.0, /* maxHeight */ null, /* imageQuality */ 100);
    // The opaque test PNG decodes without alpha, so it is encoded as JPEG.
    assertThat(outputFile, equalTo(externalDirectory.getPath() + "/scaled_pngImage.jpg"));
    assertIsJPEG(outputFile);
  }

  @Test
  public void onResizeImageIfNeeded_whenHeightIsNotNull_shouldResize_returnResizedFile()
      throws IOException {
    String outputFile =
        resizer.resizeImageIfNeeded(
            imageFile.getPath(), /* maxWidth */ null, /* maxHeight */ 50.0, /* imageQuality */ 100);
    // The opaque test PNG decodes without alpha, so it is encoded as JPEG.
    assertThat(outputFile, equalTo(externalDirectory.getPath() + "/scaled_pngImage.jpg"));
    assertIsJPEG(outputFile);
  }

  @Test
  public void onResizeImageIfNeeded_whenImagePathIsNotBitmap_shouldReturnPathAndNotNull() {
    String nonBitmapImagePath = svgImageFile.getPath();

    // Mock the static method
    try (MockedStatic<BitmapFactory> mockedBitmapFactory =
        Mockito.mockStatic(BitmapFactory.class)) {
      // Configure the method to return null when called with a non-bitmap image
      mockedBitmapFactory
          .when(() -> BitmapFactory.decodeFile(nonBitmapImagePath, null))
          .thenReturn(null);

      String resizedImagePath = resizer.resizeImageIfNeeded(nonBitmapImagePath, null, null, 100);

      assertNotNull(resizedImagePath);
      assertThat(resizedImagePath, equalTo(nonBitmapImagePath));
    }
  }

  @Test
  public void onResizeImageIfNeeded_whenResizeIsNotNecessary_shouldOnlyQueryBitmapDimensions() {
    try (MockedStatic<BitmapFactory> mockBitmapFactory =
        mockStatic(BitmapFactory.class, Mockito.CALLS_REAL_METHODS)) {
      String outputFile = resizer.resizeImageIfNeeded(imageFile.getPath(), null, null, 100);
      ArgumentCaptor<BitmapFactory.Options> argument =
          ArgumentCaptor.forClass(BitmapFactory.Options.class);
      mockBitmapFactory.verify(() -> BitmapFactory.decodeFile(anyString(), argument.capture()));
      BitmapFactory.Options capturedOptions = argument.getValue();
      assertTrue(capturedOptions.inJustDecodeBounds);
    }
  }

  @Test
  public void onResizeImageIfNeeded_whenResizeIsNecessary_shouldDecodeBitmapPixels() {
    try (MockedStatic<BitmapFactory> mockBitmapFactory =
        mockStatic(BitmapFactory.class, Mockito.CALLS_REAL_METHODS)) {
      String outputFile = resizer.resizeImageIfNeeded(imageFile.getPath(), 50.0, 50.0, 100);
      ArgumentCaptor<BitmapFactory.Options> argument =
          ArgumentCaptor.forClass(BitmapFactory.Options.class);
      mockBitmapFactory.verify(
          () -> BitmapFactory.decodeFile(anyString(), argument.capture()), times(2));
      List<BitmapFactory.Options> capturedOptions = argument.getAllValues();
      assertTrue(capturedOptions.get(0).inJustDecodeBounds);
      assertFalse(capturedOptions.get(1).inJustDecodeBounds);
    }
  }

  @Test
  public void onResizeImageIfNeeded_whenDownscaling_shouldSubsampleFromOriginalSize() {
    try (MockedStatic<BitmapFactory> mockBitmapFactory =
        mockStatic(BitmapFactory.class, Mockito.CALLS_REAL_METHODS)) {
      // The 12x7 image targets 3x2, so a sample size of 2 still decodes at least the target size.
      resizer.resizeImageIfNeeded(wideJPG.getPath(), 3.0, null, 100);
      ArgumentCaptor<BitmapFactory.Options> argument =
          ArgumentCaptor.forClass(BitmapFactory.Options.class);
      mockBitmapFactory.verify(
          () -> BitmapFactory.decodeFile(anyString(), argument.capture()), times(2));
      assertThat(argument.getAllValues().get(1).inSampleSize, equalTo(2));
    }
    SizeFCompat scaledSize =
        resizer.readFileDimensions(externalDirectory.getPath() + "/scaled_jpgImageWide.jpg");
    assertThat(scaledSize.getWidth(), equalTo(3.0F));
    assertThat(scaledSize.getHeight(), equalTo(2.0F));
  }

  @Test
  public void
      onResizeImageIfNeeded_whenImageIsVertical_WidthIsGreaterThanOriginal_shouldResizeCorrectly() {
    String outputFile = resizer.resizeImageIfNeeded(tallJPG.getPath(), 5.0, 5.0, 100);
    SizeFCompat originalSize =
        resizer.readFileDimensions(externalDirectory.getPath() + "/scaled_jpgImageTall.jpg");

    float width = originalSize.getWidth();
    float height = originalSize.getHeight();
    assertThat(width, equalTo(3.0F));
    assertThat(height, equalTo(5.0F));
  }

  @Test
  public void
      onResizeImageIfNeeded_whenImageIsVertical_HeightIsGreaterThanOriginal_shouldResizeCorrectly() {
    String outputFile = resizer.resizeImageIfNeeded(tallJPG.getPath(), 3.0, 10.0, 100);
    SizeFCompat originalSize =
        resizer.readFileDimensions(externalDirectory.getPath() + "/scaled_jpgImageTall.jpg");

    float width = originalSize.getWidth();
    float height = originalSize.getHeight();
    assertThat(width, equalTo(3.0F));
    assertThat(height, equalTo(5.0F));
  }

  @Test
  public void
      onResizeImageIfNeeded_whenImageIsVertical_HeightAndWidthIsGreaterThanOriginal_shouldNotResize() {
    String outputFile = resizer.resizeImageIfNeeded(tallJPG.getPath(), 10.0, 10.0, 100);
    SizeFCompat originalSize =
        resizer.readFileDimensions(externalDirectory.getPath() + "/scaled_jpgImageTall.jpg");

    float width = originalSize.getWidth();
    float height = originalSize.getHeight();
    assertThat(width, equalTo(4.0F));
    assertThat(height, equalTo(7.0F));
  }

  @Test
  public void
      onResizeImageIfNeeded_whenImageIsHorizontal_WidthIsGreaterThanOriginal_shouldResizeCorrectly() {
    String outputFile = resizer.resizeImageIfNeeded(wideJPG.getPath(), 10.0, 20.0, 100);
    SizeFCompat originalSize =
        resizer.readFileDimensions(externalDirectory.getPath() + "/scaled_jpgImageWide.jpg");

    float width = originalSize.getWidth();
    float height = originalSize.getHeight();
    assertThat(width, equalTo(10.0F));
    assertThat(height, equalTo(6.0F));
  }

  @Test
  public void
      onResizeImageIfNeeded_whenImageIsHorizontal_HeightIsGreaterThanOriginal_shouldResizeCorrectly() {
    String outputFile = resizer.resizeImageIfNeeded(wideJPG.getPath(), 10.0, 10.0, 100);
    SizeFCompat originalSize =
        resizer.readFileDimensions(externalDirectory.getPath() + "/scaled_jpgImageWide.jpg");

    float width = originalSize.getWidth();
    float height = originalSize.getHeight();
    assertThat(width, equalTo(10.0F));
    assertThat(height, equalTo(6.0F));
  }

  @Test
  public void
      onResizeImageIfNeeded_whenImageIsHorizontal_HeightAndWidthIsGreaterThanOriginal_shouldNotResize() {
    String outputFile = resizer.resizeImageIfNeeded(wideJPG.getPath(), 100.0, 100.0, 100);
    SizeFCompat originalSize =
        resizer.readFileDimensions(externalDirectory.getPath() + "/scaled_jpgImageWide.jpg");

    float width = originalSize.getWidth();
    float height = originalSize.getHeight();
    assertThat(width, equalTo(12.0F));
    assertThat(height, equalTo(7.0F));
  }
}
